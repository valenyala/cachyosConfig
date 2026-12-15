---
name: uv-python
description: Use whenever Python is involved - running a script, installing or adding a dependency, creating a project or virtualenv, pinning an interpreter, or invoking a Python CLI tool. Everything goes through uv; pip, python -m venv, virtualenv, pipx, poetry and bare python/python3 are not used on this machine.
---

# Python is always driven by uv

`uv` is the only Python entry point on this machine. There is no system-wide
Python to install into, so `pip install` either fails or pollutes something it
should not. Reach for the uv equivalent every time.

## The mapping

| Instead of | Use |
| --- | --- |
| `python script.py`, `python3 script.py` | `uv run script.py` |
| `pip install X` | `uv add X` (in a project) |
| `pip install -r requirements.txt` | `uv pip install -r requirements.txt` (into a uv venv) |
| `pip uninstall X` | `uv remove X` |
| `python -m venv .venv` / `virtualenv` | `uv venv` |
| `pipx run X` / one-off CLI tool | `uvx X` |
| `pipx install X` | `uv tool install X` |
| `pyenv install 3.12` | `uv python install 3.12` |
| `python -m pytest` | `uv run pytest` |
| `pip freeze > requirements.txt` | `uv lock` (commit `uv.lock`) |

## Rules

- **Never** run `pip`, `pip3`, `easy_install`, `virtualenv`, `pipx`, `poetry`,
  `pdm` or `conda`. If a README says to, translate it to the uv command above.
- **Never** invoke a bare `python`/`python3` for anything more than
  `python --version`-style checks. `uv run` picks the right interpreter and
  syncs the environment first; a bare call silently uses whatever happens to be
  on `PATH`.
- Do not manually `source .venv/bin/activate`. `uv run` does not need it.
- New project: `uv init <name>`, then `uv add` the dependencies. Do not
  hand-write a `requirements.txt` when a `pyproject.toml` + `uv.lock` will do.
- Existing project with only `requirements.txt`: `uv venv && uv pip install -r
  requirements.txt`, or migrate it with `uv init` + `uv add -r
  requirements.txt` if the user wants a lockfile.
- Commit `pyproject.toml` and `uv.lock`; never commit `.venv/`.
- A standalone script with dependencies gets inline metadata rather than a
  project:

  ```python
  # /// script
  # requires-python = ">=3.12"
  # dependencies = ["httpx"]
  # ///
  ```

  then just `uv run script.py` - uv resolves the deps on the fly.
- Need a specific interpreter for one command: `uv run --python 3.11 ...`.
  Pin it for a project with `uv python pin 3.11` (writes `.python-version`).

## When something fails

- `ModuleNotFoundError` under `uv run` means the dependency is missing from the
  project - `uv add` it, don't `pip install` it.
- A tool that must be on `PATH` for other programs (a language server, a
  formatter) belongs in `~/.config/cachyos` as a package, or `uv tool install`;
  a one-shot invocation belongs in `uvx`.
