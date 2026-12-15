---
name: cli-anything-libreoffice
description: Build Writer, Calc and Impress documents from the command line - ODT/ODS/ODP natively, DOCX/XLSX/PPTX/PDF/HTML/CSV via export - without opening a GUI. Use when asked to build, fill in or render a document, spreadsheet or presentation from data you already have. Project state is a JSON file, and --json output is available for agents. It cannot import or edit existing Office/ODF files.
---

# cli-anything-libreoffice

A command-line interface for building documents, producing real ODF files (ZIP
archives with XML). Designed for AI agents and power users who need to create
Writer, Calc, and Impress documents without a GUI.

Upstream: https://github.com/HKUDS/CLI-Anything (`libreoffice/agent-harness`).

> **Read "State Management" before you script anything.** The session is
> in-process only: one-shot subcommands mutate it and exit **without writing
> your `--project` file**, so a chain of `calc set-cell` calls silently produces
> an empty document. Build documents by scripting the Python API (recipe below);
> use the CLI for `document new`, `export render`, and inspection.

## Installation

There is no system Python on this machine, so run it through `uv` (see the
`uv-python` skill) rather than `pip`:

```bash
# One-off / occasional use - no install step, uv fetches it into a cache
uvx --from cli-anything-libreoffice cli-anything-libreoffice --help

# Or put it on PATH permanently
uv tool install cli-anything-libreoffice
```

**Prerequisites:**
- Python 3.10+ (uv provisions it: `uv python install 3.12`)
- libreoffice, already installed here via `~/.config/cachyos/user/01-packages.sh`;
  `export render` shells out to it for PDF and other converted formats.

The examples below write `cli-anything-libreoffice` for brevity - prefix with
`uvx --from cli-anything-libreoffice` if you have not run `uv tool install`.

## Usage

### Basic Commands

```bash
# Show help
cli-anything-libreoffice --help

# Start interactive REPL mode
cli-anything-libreoffice

# Create a new project
cli-anything-libreoffice document new --type writer -o project.json

# Run with JSON output (for agent consumption)
cli-anything-libreoffice --project project.json --json document info
```

There is no `project` command group - upstream's README says `project new`,
but the real group is `document`, and the project file is selected with the
top-level `--project` option (before the subcommand), not `-p`.

### REPL Mode

When invoked without a subcommand, the CLI enters an interactive REPL session:

```bash
cli-anything-libreoffice
# Enter commands interactively with tab-completion and history
```

The REPL is the only interactive mode where edits accumulate, since one process
holds the session for the whole run - remember to `document save` before quitting.

Do not start the REPL from an agent session - it blocks. Use one-shot subcommands
with `--json` for inspection and rendering, and the scripted Python API for the
edits themselves.

## Command Groups

### Document

Document management commands.

| Command | Description |
|---------|-------------|
| `new` | Create a new document (writes the project JSON given by `-o`) |
| `open` | Open a project JSON file - **project JSON only**, not `.docx`/`.ods` |
| `save` | Write the in-memory project back to JSON (REPL / in-process only) |
| `info` | Show document information |
| `profiles` | List available page profiles |
| `json` | Print raw project JSON |

Upstream's README also documents `document import` and `document import-formats`;
neither exists in 1.0.0, and `open` rejects anything that is not a project JSON.
**There is no import path at all** - this tool writes documents, it does not read
them. To work from an existing `.docx`/`.xlsx`, convert it yourself
(`soffice --headless --convert-to csv|html …`), parse that, and build a fresh
project.

### Writer

Writer (word processor) commands.

| Command | Description |
|---------|-------------|
| `add-paragraph` | Add a paragraph to the document |
| `add-heading` | Add a heading to the document |
| `add-list` | Add a list to the document |
| `add-table` | Add a table to the document |
| `add-page-break` | Add a page break |
| `remove` | Remove a content item by index |
| `list` | List all content items |
| `set-text` | Set the text of a content item |

### Calc

Calc (spreadsheet) commands.

| Command | Description |
|---------|-------------|
| `add-sheet` | Add a new sheet |
| `remove-sheet` | Remove a sheet by index |
| `rename-sheet` | Rename a sheet |
| `set-cell` | Set a cell value |
| `get-cell` | Get a cell value |
| `list-sheets` | List all sheets |

### Impress

Impress (presentation) commands.

| Command | Description |
|---------|-------------|
| `add-slide` | Add a slide to the presentation |
| `remove-slide` | Remove a slide by index |
| `set-content` | Update a slide's title and/or content |
| `list-slides` | List all slides |
| `add-element` | Add an element to a slide |

### Style Group

Style management commands.

| Command | Description |
|---------|-------------|
| `create` | Create a new style |
| `modify` | Modify an existing style |
| `list` | List all styles |
| `apply` | Apply a style to a content item (Writer only) |
| `remove` | Remove a style |

### Export Group

Export/render commands.

| Command | Description |
|---------|-------------|
| `presets` | List export presets |
| `preset-info` | Show preset details |
| `render` | Export the document to a file |

### Session

Session management commands.

| Command | Description |
|---------|-------------|
| `status` | Show session status |
| `undo` | Undo the last operation |
| `redo` | Redo the last undone operation |
| `history` | Show undo history |

## Examples

### A whole document, end to end (the recipe that works)

Verified against version 1.0.0 with LibreOffice 26.2. Script the content through
the Python API in one process, ending in `save_document`; then hand the saved
project to the CLI to render.

```python
# build_doc.py
from cli_anything.libreoffice.core import document as doc_mod
from cli_anything.libreoffice.core import calc as calc_mod   # or writer / impress

proj = doc_mod.create_document(doc_type="calc", name="Demo")  # writer|calc|impress
calc_mod.rename_sheet(proj, 0, "Data")
calc_mod.set_cell(proj, ref="A1", value="Name", cell_type="string")
calc_mod.set_cell(proj, ref="B1", value=42, cell_type="float")  # numbers need float

doc_mod.save_document(proj, "/abs/path/demo.lo-cli.json")       # THIS is what persists
```

```bash
uv run --no-project --with cli-anything-libreoffice python build_doc.py

# Render. The extension of OUTPUT_PATH is NOT what picks the format - without
# -p/--preset you get the native ODF file under whatever name you gave.
cli-anything-libreoffice --project /abs/path/demo.lo-cli.json \
    export render /abs/path/demo.ods -p ods --overwrite
```

The core modules cover everything the subcommands do (`writer.add_heading`,
`calc.set_cell`, `impress.add_slide`, `styles.create_style`), take the project
dict as their first argument, and mutate it in place. A few names differ from
the CLI - `writer.set_content_text`, `impress.set_slide_content` - and a few
functions have no subcommand at all: `calc.clear_cell`, `calc.get_sheet_data`,
`impress.move_slide`, `impress.duplicate_slide`, `writer.get_content`.

Presets are `odt`, `ods`, `odp`, `html`, `text`, `pdf`, `docx`, `xlsx`, `pptx`,
`csv`; `export presets` lists them, and everything but the native ODF/HTML/text
ones shells out to the installed LibreOffice.

### Why not chain CLI subcommands

```bash
cli-anything-libreoffice --json document new --type writer -n Demo -o demo.json
cli-anything-libreoffice --project demo.json --json writer add-heading -t "Hello" -l 1
cli-anything-libreoffice --project demo.json --json writer list   # -> []
```

The third call prints `[]`: the second process loaded `demo.json`, added the
heading to its in-memory session, reported success, and exited without saving.
Every mutating subcommand behaves this way. Verifying with `writer list` /
`calc get-cell` from a *separate* invocation is the cheap way to catch it.

### Interactive REPL Session

For a human at a terminal - do not launch this from an agent session, it blocks.

```bash
cli-anything-libreoffice
# Enter commands interactively
# Use 'help' to see available commands
# Use 'undo' and 'redo' for history navigation
```

## State Management

The session is a module-level global in a single process. `--project` loads the
JSON into it; mutating commands change it; **only `document save` writes it back**,
and there is no autosave on exit. Because each one-shot invocation is a fresh
process, a mutation and the `document save` that would persist it can never be in
the same run - so from a shell or an agent, nothing you do with `writer`, `calc`,
`impress` or `style` subcommands survives the command.

That leaves two working modes:

- **Scripted API** (use this from an agent): mutate and `save_document` in one
  Python process, per the recipe above.
- **REPL** (human at a terminal): one process holds the session, so edits
  accumulate and `document save` persists them. It blocks - never launch it from
  an agent session.

Within a single process you also get:

- **Undo/Redo**: up to 50 levels, via `session undo` / `redo` / `history`. These
  are in-process too, and equally useless across one-shot invocations.
- **Session tracking**: `session status` shows the modified flag and project path.

There is no import: project state only ever comes from `document new` or a
project JSON previously written by this tool.

## Output Formats

All commands support dual output modes:

- **Human-readable** (default): Tables, colors, formatted text
- **Machine-readable** (`--json` flag): Structured JSON for agent consumption

```bash
# Human output
cli-anything-libreoffice --project project.json document info

# JSON output for agents
cli-anything-libreoffice --project project.json --json document info
```

## For AI Agents

When using this CLI programmatically:

1. **Build content through the Python API**, not chained subcommands - one-shot
   mutations are discarded (see State Management). End the script with
   `document.save_document(proj, path)`.
2. **Always use `--json` flag** for parseable output
3. **Check return codes** - 0 for success, non-zero for errors. Note that a
   discarded mutation still exits 0 and reports success.
4. **Parse stderr** for error messages on failure
5. **Use absolute paths** for all file operations
6. **Verify outputs exist** after export operations - and check the rendered
   file is really the format you asked for, since a missing `--preset` silently
   yields ODF content under your chosen filename. `soffice --headless
   --convert-to csv` is a quick way to read a rendered `.ods` back.
7. **Pass text with `-t`**, never positionally (subcommands only; the API takes
   `text=`)
8. **Numbers need `cell_type="float"`** (`--type float` on the CLI), or they land
   as text and won't sum or sort

## More Information

- Full documentation: See README.md in the package
- Test coverage: See TEST.md in the package
- Methodology: See HARNESS.md in the cli-anything-plugin

## Version

Upstream SKILL.md version 1.0.0, fetched 2026-08-14; install section adapted to
uv for this machine.

Corrected 2026-08-14 against package 1.0.0 after building a spreadsheet with it:
one-shot subcommands do not persist (upstream claimed each command rewrites the
project in place), `document import` / `import-formats` do not exist and there is
no import path at all, and the export preset list is now the real one. Re-verify
these if the package is upgraded.
