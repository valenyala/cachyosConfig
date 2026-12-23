"""Run the prompt repo's grep patterns over a source tree. Stdlib only.

usage: uv run --no-project python -I surface.py <srcdir> <outdir> [--sol|--rs]

Reads the `rg` lines from common/grep-patterns.md, so the patterns follow that
repo. Only `rg` with -i/--glob is accepted and no shell is used. Tests, mocks
and dependencies are skipped. Writes one file per section plus summary.txt.
"""
import re, shlex, subprocess, sys
from pathlib import Path

PATTERNS = Path("/data/web3/web3-sec-ai-prompts/common/grep-patterns.md")
SKIP = ["node_modules", "out", "artifacts", "cache", "target", "typechain*",
        "test", "tests", "mock", "mocks", "script", "scripts", ".git"]
args = [a for a in sys.argv[1:] if not a.startswith("--")]
if len(args) != 2:
    sys.exit(__doc__)
src, out = Path(args[0]).resolve(), Path(args[1])
if not src.is_dir():
    sys.exit(f"no such directory: {src}")
want = "*.rs" if "--rs" in sys.argv else "*.sol"
excl = [x for d in SKIP for x in ("--glob", f"!**/{d}/**")]
excl += ["--glob", "!*.t.sol", "--glob", "!*.s.sol", "--glob", "!*[Mm]ock*.sol"]
# Skip lib/ only where it is a Foundry dependency folder: src/lib is first-party.
deps = [d for d in src.rglob("lib") if d.is_dir() and "node_modules" not in d.parts
        and any((d.parent / f).exists() for f in ("foundry.toml", ".gitmodules", "remappings.txt"))]
excl += [x for d in deps for x in ("--glob", f"!/{d.relative_to(src)}/**")]
out.mkdir(parents=True, exist_ok=True)

section, results, skipped = "misc", {}, []
for line in PATTERNS.read_text().splitlines():
    if line.startswith("### "):
        section = re.sub(r"[^a-z0-9]+", "-", line[4:].lower()).strip("-")
    if not line.startswith("rg "):
        continue
    try:
        toks = shlex.split(line, comments=True)[1:]
    except ValueError:
        skipped.append(line); continue
    pat, globs, flags, i, ok = None, [], [], 0, True
    while i < len(toks):
        if toks[i] == "--glob" and i + 1 < len(toks):
            globs.append(toks[i + 1]); i += 1
        elif toks[i] == "-i":
            flags.append("-i")
        elif toks[i].startswith("-") or pat is not None:
            ok = False
        else:
            pat = toks[i]
        i += 1
    if not ok or pat is None:
        skipped.append(line); continue
    if want not in globs and not (want == "*.rs" and "Cargo.toml" in globs):
        continue
    cmd = ["rg", "--no-config", "-n", "--no-heading", "--color=never", "--sort=path", *flags]
    cmd += [x for g in globs for x in ("--glob", g)] + excl + ["-e", pat, "."]
    r = subprocess.run(cmd, cwd=src, capture_output=True, text=True)
    if r.returncode > 1:
        skipped.append(f"{line}  ({r.stderr.strip().splitlines()[0]})"); continue
    results.setdefault(section, []).append((pat, r.stdout.splitlines()))

summary = [f"source: {src}", f"skipped dependency folders: {[str(d.relative_to(src)) for d in deps]}", ""]
for sec, rows in results.items():
    with (out / f"{sec}.txt").open("w") as f:
        for pat, hits in rows:
            f.write(f"### {pat}  [{len(hits)}]\n" + "\n".join(hits) + "\n\n")
            summary.append(f"{len(hits):6}  {sec:32} {pat}")
if skipped:
    summary += ["", "NOT RUN (unsupported syntax, run by hand):", *skipped]
(out / "summary.txt").write_text("\n".join(summary) + "\n")
print("\n".join(summary))
