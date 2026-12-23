"""Read-only live state for EVM contracts. Stdlib only.

usage: uv run --no-project python -I onchain.py <assets.json | chain:0xaddr ...> <workspace>

For each address: code size, proxy implementation/admin/beacon, owner, paused,
native balance, and the verified source of the live implementation from
Sourcify (saved under <workspace>/deployed/). Writes evidence/onchain.json.
Override a public RPC with e.g. RPC_1=https://... (the chain id).
"""
import json, os, re, sys, time, urllib.error, urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path, PurePosixPath

CHAINS = {  # explorer host -> (chain id, public RPC)
    "etherscan.io": (1, "https://ethereum-rpc.publicnode.com"),
    "arbiscan.io": (42161, "https://arbitrum-one-rpc.publicnode.com"),
    "basescan.org": (8453, "https://base-rpc.publicnode.com"),
    "bscscan.com": (56, "https://bsc-rpc.publicnode.com"),
    "polygonscan.com": (137, "https://polygon-bor-rpc.publicnode.com"),
    "optimistic.etherscan.io": (10, "https://optimism-rpc.publicnode.com"),
    "snowtrace.io": (43114, "https://avalanche-c-chain-rpc.publicnode.com"),
    "celoscan.io": (42220, "https://forno.celo.org"),
    "gnosisscan.io": (100, "https://gnosis-rpc.publicnode.com"),
}
RPC = {cid: os.environ.get(f"RPC_{cid}", url) for cid, url in CHAINS.values()}
SLOTS = {
    "implementation": "0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc",
    "admin": "0xb53127684a568b3173ae13b9f8a6016e243e63b6e8ee1178d6a717850b5d6103",
    "beacon": "0xa3f0ad74e5423aebfd80d3ef4346578335a9a72aeaee59ff6cb3582b35133d50",
    "zos_implementation": "0x7050c9e0f4ca769c69bd3a8ef740bc37934f8e2c036e5a723fd8ee048ed3f8c3",
}

def http(url, body=None):
    req = urllib.request.Request(url, data=json.dumps(body).encode() if body else None,
                                 headers={"Content-Type": "application/json", "User-Agent": "Mozilla/5.0"})
    for attempt in range(4):
        try:
            return json.load(urllib.request.urlopen(req, timeout=40))
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return None
            if e.code not in (403, 429, 500, 502, 503, 504) or attempt == 3:
                raise
        except OSError:
            if attempt == 3:
                raise
        time.sleep(2 ** attempt)

def rpc(cid, method, *params, soft=False):
    r = http(RPC[cid], {"jsonrpc": "2.0", "id": 1, "method": method, "params": list(params)})
    if "error" in r:
        # A reverted call is an answer; anything else must not look like "empty".
        if soft and re.search(r"revert|invalid opcode|out of gas", str(r["error"]), re.I):
            return None
        raise RuntimeError(r["error"])
    return r["result"]

def addr(word):
    h = (word or "0x")[2:]
    return "0x" + h[-40:] if len(h) == 64 and int(h, 16) and int(h, 16) < 2 ** 160 else None

def inspect(cid, a, block):
    code = rpc(cid, "eth_getCode", a, block)[2:]
    d = {"chain": cid, "address": a, "code_bytes": len(code) // 2}
    if not code:
        return d | {"note": "no code (EOA, or wrong chain)"}
    for k, s in SLOTS.items():
        if v := addr(rpc(cid, "eth_getStorageAt", a, s, block)):
            d[k] = v
    if m := re.match(r"363d3d373d3d3d363d73([0-9a-f]{40})5af43d82803e903d91602b57fd5bf3", code):
        d["implementation"] = "0x" + m[1]
        d["proxy"] = "EIP-1167 clone"
    call = lambda to, sel: rpc(cid, "eth_call", {"to": to, "data": sel}, block, soft=True)
    if "beacon" in d and "implementation" not in d:
        d["implementation"] = addr(call(d["beacon"], "0x5c60da1b"))
    d.setdefault("implementation", d.pop("zos_implementation", None))
    if not d["implementation"] and len(code) // 2 < 2500 and "f4" in re.findall("..", code):
        d["note"] = "small code containing DELEGATECALL byte, no standard slot: check for a custom proxy"
    d["owner"] = addr(call(a, "0x8da5cb5b"))
    p = call(a, "0x5c975abb")
    d["paused"] = bool(int(p, 16)) if p and len(p) == 66 else None
    d["native_balance"] = int(rpc(cid, "eth_getBalance", a, block), 16) / 1e18
    return d

def source(cid, a, dest):
    r = http(f"https://sourcify.dev/server/v2/contract/{cid}/{a}?fields=compilation,sources")
    if not r or not r.get("sources"):
        return "not on Sourcify (try `cast source` with an Etherscan key)"
    for path, s in r["sources"].items():
        parts = [p for p in PurePosixPath(path.replace("\\", "/")).parts if p not in ("/", "..", ".")]
        f = dest.joinpath(*(re.sub(r"[^\w.@+-]", "_", p) for p in parts))
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(s["content"])
    comp = r.get("compilation") or {}
    (dest / "compilation.json").write_text(json.dumps(comp, indent=1))
    return f"{comp.get('name')} ({comp.get('compilerVersion')}), match={r.get('match')}"

if len(sys.argv) < 3:
    sys.exit(__doc__)
*inputs, ws = sys.argv[1:]
ws, targets, skipped = Path(ws), [], []
for x in inputs:
    if x.endswith(".json"):
        for asset in json.loads(Path(x).read_text()):
            u = asset.get("url") or ""
            host = re.sub(r"^https?://(www\.)?", "", u).split("/")[0]
            m = re.search(r"0x[0-9a-fA-F]{40}(?![0-9a-fA-F])", u)
            if m and host in CHAINS:
                targets.append((CHAINS[host][0], m[0], asset.get("description")))
            else:
                skipped.append(f"{asset.get('description')}: {u}")
            for x in re.findall(r"0x[0-9a-fA-F]{40}(?![0-9a-fA-F])", asset.get("description") or ""):
                if x.lower() not in u.lower():
                    skipped.append(f"address only in the description: {x} ({asset['description'][:90]})")
    elif m := re.fullmatch(r"(\d+):(0x[0-9a-fA-F]{40})", x):
        if int(m[1]) not in RPC:
            if f"RPC_{m[1]}" not in os.environ:
                sys.exit(f"no RPC for chain {m[1]}; set RPC_{m[1]}")
            RPC[int(m[1])] = os.environ[f"RPC_{m[1]}"]
        targets.append((int(m[1]), m[2], None))
    else:
        sys.exit(f"cannot parse {x!r}; use <chain id>:0x<address>")

targets = list(dict.fromkeys(targets))
blocks, down = {}, {}
for cid in {c for c, _, _ in targets}:  # one block per chain, so rows are comparable
    try:
        blocks[cid] = rpc(cid, "eth_blockNumber")
    except Exception as e:
        down[cid] = f"RPC unavailable: {type(e).__name__}: {e}"[:200]

def row(target):
    cid, a, desc = target
    try:
        if cid in down:
            raise RuntimeError(down[cid])
        d = inspect(cid, a, blocks[cid])
        if d["code_bytes"]:
            impl = d.get("implementation") or a
            try:
                d["source"] = source(cid, impl, ws / "deployed" / f"{cid}-{impl}")
            except Exception as e:  # keep the state that was already read
                d["source_error"] = f"{type(e).__name__}: {e}"[:200]
    except Exception as e:  # one failed asset must not hide the rest
        d = {"chain": cid, "address": a, "error": f"{type(e).__name__}: {e}"[:200]}
    return {"asset": desc, "block": int(blocks[cid], 16) if cid in blocks else None} | d

rows = []
with ThreadPoolExecutor(6) as pool:  # low on purpose: these are shared public RPCs
    for r in pool.map(row, targets):
        rows.append(r)
        print(json.dumps({k: v for k, v in r.items() if v is not None}, ensure_ascii=False), flush=True)
(ws / "evidence").mkdir(parents=True, exist_ok=True)
(ws / "evidence" / "onchain.json").write_text(json.dumps(rows, indent=1, ensure_ascii=False) + "\n")
errs = sum("error" in r or "source_error" in r for r in rows)
print(f"{len(rows)} contracts, {errs} errors -> {ws / 'evidence' / 'onchain.json'}")
for s in skipped:
    print("NOT CHECKED:", s)
