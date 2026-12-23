"""Extract an Immunefi program record into <outdir>. Stdlib only.

usage: uv run --no-project python -I scope.py <slug-or-url> <outdir>

Writes program.json (full record), assets.json, impacts.json, rewards.json and
scope.md (readable digest of rules, exclusions and known issues).
"""
import json, re, sys, urllib.request
from pathlib import Path

if len(sys.argv) != 3:
    sys.exit(__doc__)
m = re.search(r"bug-bounty/([^/?#]+)", sys.argv[1])
slug = m.group(1) if m else sys.argv[1].strip("/")
if not re.fullmatch(r"[A-Za-z0-9._-]+", slug):
    sys.exit(f"bad slug: {slug!r}")
out = Path(sys.argv[2])
url = f"https://immunefi.com/bug-bounty/{slug}/scope/"
req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
try:
    html = urllib.request.urlopen(req, timeout=60).read().decode("utf-8", "replace")
except OSError as e:
    sys.exit(f"cannot read {url}: {e}")

chunks = re.findall(r'self\.__next_f\.push\(\[1,"((?:[^"\\]|\\.)*)"\]\)', html, re.S)
flight = "".join(json.loads(f'"{c}"') for c in chunks)
start = flight.find('"bounty":{')
if start < 0:
    sys.exit(f"no program record in {url}: wrong slug, or the page format changed. "
             "Fall back to reading the page and say so in RECON.md.")
bounty, _ = json.JSONDecoder().raw_decode(flight[start + len('"bounty":'):])

# Long strings are stored out of line as `<id>:T<hex byte length>,<text>` and
# referenced as "$<id>".
# Text rows have no trailing newline, so rows must be walked in order.
raw = flight.encode()
texts, pos = {}, 0
while pos < len(raw):
    t = re.compile(rb"([0-9a-f]+):T([0-9a-f]+),").match(raw, pos)
    if t:
        pos = t.end() + int(t[2], 16)
        texts[t[1].decode()] = raw[t.end():pos].decode("utf-8", "replace")
    else:
        nl = raw.find(b"\n", pos)
        pos = len(raw) if nl < 0 else nl + 1
missing = []

def resolve(v, path=""):
    if isinstance(v, dict):
        return {k: resolve(x, f"{path}.{k}") for k, x in v.items()}
    if isinstance(v, list):
        return [resolve(x, f"{path}[{i}]") for i, x in enumerate(v)]
    if isinstance(v, str) and re.fullmatch(r"\$[0-9a-f]+", v):
        if v[1:] in texts:
            return texts[v[1:]]
        missing.append(path)
    return v

b = resolve(bounty)
out.mkdir(parents=True, exist_ok=True)
dump = lambda name, obj: (out / name).write_text(json.dumps(obj, indent=1, ensure_ascii=False) + "\n")
dump("program.json", b)
for k in ("assets", "impacts", "rewards"):
    dump(f"{k}.json", b.get(k) or [])

md = [f"# {b.get('project')}: program record", "", f"Source: {url}", ""]
for k in ("maxBounty", "launchDate", "updatedDate", "endDate", "pausedAt", "kyc", "primacy",
          "proofOfConceptType", "isPayToSubmit", "payToSubmitFeeUsdc", "rewardsToken",
          "rewardsTokenNetwork", "responsiblePublicationCategory", "attackTimeInterval",
          "reductionPercentage", "inviteOnly", "features", "eligibilityCriteria"):
    md.append(f"- {k}: {b.get(k)}")
md += ["", "## Rewards", ""]
for r in b.get("rewards") or []:
    md.append("- " + ", ".join(f"{k}={v}" for k, v in r.items() if k != "id" and v is not None))
md += ["", f"## Assets ({len(b.get('assets') or [])})", ""]
for a in b.get("assets") or []:
    poi = " [Primacy of Impact]" if a.get("isPrimacyOfImpact") else ""
    md.append(f"- {a.get('type')} | {a.get('description')} | {a.get('url')} | added {str(a.get('addedAt'))[:10]}{poi}")
md += ["", f"## Impacts ({len(b.get('impacts') or [])})", ""]
order = {"critical": 0, "high": 1, "medium": 2, "low": 3}
for i in sorted(b.get("impacts") or [], key=lambda i: (str(i.get("type")), order.get(i.get("severity"), 9))):
    md.append(f"- {i.get('type')} | {i.get('severity')} | {i.get('title')}")
# Every remaining rules-like field, found by name so new ones are not dropped.
pat = re.compile(r"scope|rule|prohibit|activit|limitation|knownissue|body|overview|prioriti|audit|codebase|documentation|eligibilityCriteriaAdd", re.I)
for k, v in b.items():
    if pat.search(k) and v not in (None, "", ".", [], "_blank_"):
        md += ["", f"## {k}", "", v if isinstance(v, str) else json.dumps(v, indent=1, ensure_ascii=False)]
(out / "scope.md").write_text("\n".join(md) + "\n")

print(f"{b.get('project')}: {len(b.get('assets') or [])} assets, {len(b.get('impacts') or [])} impacts, "
      f"max ${b.get('maxBounty')}, updated {str(b.get('updatedDate'))[:10]} -> {out}")
if b.get("pausedAt") or b.get("endDate"):
    print(f"WARNING: program paused/ended (pausedAt={b.get('pausedAt')}, endDate={b.get('endDate')})")
if missing:
    print("WARNING: unresolved text references, read these on the page:", ", ".join(missing))
