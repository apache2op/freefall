# windows-local — an accessible, accurate, free Windows toolkit for Freefall

This folder is a small add-on for running Freefall's **Python brain** on Windows with a
**free, on-device model that actually clicks the right thing** — plus friendly ways to
start it (a chat launcher, a tiny window, one-line commands, Start Menu / Desktop
shortcuts) and two beginner-friendly guides.

It was built because Freefall's native Windows client (`freefall-windows.exe`, v0.3.0)
is **unsigned** and blocked by **Smart App Control** on some PCs (upstream issue
[#1826](https://github.com/walidboulanouar/freefall/issues/1826)), while the Python
brain (signed Python) keeps working. The stock local models (qwen3.5:4b, etc.) were
slow and aimed poorly in testing, so this repo adds a **MolmoWeb2 adapter**.

## What is added to the Freefall source

| File | What it does |
|---|---|
| `src/freefall/providers/molmoweb.py` | **MolmoWebProvider**: talks to Ai2's MolmoWeb2 models (`ollama:molmoweb2:9b` / `:4b`) in their native conversation format (system `molmoweb`, goal, observations, screenshots) and translates their `computer_use` tool calls (0–1000 grid, `left_click` / `click` / `key` / `type` / `scroll` / `wait` / `terminate`, …) into Freefall command lines in frame pixels. Tolerant of the action names the model really emits; falls back to passing through plain Freefall command lines. |
| `src/freefall/providers/openai_compatible.py` (`create()`) | Picks `MolmoWebProvider` for `ollama:molmoweb*` models. Everything else is unchanged. |
| `tests/test_provider_molmoweb.py` | 17 offline unit tests (real captured replies, aliases, keys, scroll sign, payload format, mocked SSE stream). |

Freefall's safety gate, confirmations, dry-run/live executor and logging are untouched.
`visit_url` / `history_back` are dropped (the terminal runner cannot open links).

### Measured accuracy (this PC: 1920×1080 → 1280×720 frame, taskbar icons; frame px error)

| Model / prompt | Start (430,699) | Chrome (627,699) | File Explorer (556,699) | VS Code (704,699) | Time / step |
|---|---|---|---|---|---|
| `qwen3.5:4b`, stock Freefall prompt | ✗ Search box | — | — | — | ~65 s |
| `molmoweb2:4b`, native adapter | ~10 px (edge) | ✗ +13 px | ~7 px (edge) | ✗ far off | 45–70 s |
| **`molmoweb2:9b`, native adapter (default)** | **✓ 6 px** | **✓ 5 px** | **✓ 6 px** | ✗ Terminal icon (−44 px)* | **75–110 s** |

\* 9B picked the right VS Code icon once in an earlier run; it can confuse lookalike
icons. Small sample, CPU-only laptop (i5-1135G7, 16 GB RAM) — treat as directional.

## The toolkit (`windows-local/`)

| Script | What it is |
|---|---|
| `freefall-chat.cmd` / `.ps1` | **Friendly launcher** (Desktop / Start Menu shortcut *Freefall Local*): asks for a task, shows the dry-run plan (clicks nothing), then asks *"Do it for real? [y/N]"* and runs it live. |
| `freefall-gui.cmd` / `.ps1` (+ `freefall-gui-run.ps1`) | **Freefall Local (window)**: a small WinForms window — task box, *1. Show plan (dry run)*, *2. Do it for real*, *Stop*, live output pane. |
| `freefall-ask.cmd`, `freefall-do.cmd` (+ `freefall-task.ps1`) | One-line tasks: `freefall-ask "Click the Start button"` (dry run), `freefall-do "Click the Start button"` (live, asks to type `live`). |
| `freefall-auto.cmd` / `.ps1` | **Cloud-first with automatic local fallback**: `freefall-auto run --text "…" [--live]` tries OpenRouter's free cloud models first; if they fail before any command ran (HTTP 429/503, missing key, …), it retries the same task with local `molmoweb2:9b`. |
| `freefall.cmd`, `freefall-local.cmd`, `freefall-cli.ps1` | The base launcher: uses this repo's `.venv` (for the adapter) when present, else the MSI's bundled Python; loads API keys/`FREEFALL_*` saved in the user environment; keeps logs in `%USERPROFILE%\.freefall\runs`; `freefall replay` reads that folder. |
| `Set-FreefallKey.cmd` / `.ps1` | Pick provider/model and save API keys with hidden input (writes `%USERPROFILE%\.config\freefall\config.toml`). |
| `install-shortcuts.cmd` / `.ps1` | Creates Start Menu shortcuts *Freefall Local* and *Freefall Local (window)*, and a Desktop shortcut *Freefall Local*. |
| `Freefall-Guide.md` | Full guide: setup, commands, accuracy notes, upstream status, troubleshooting, uninstall. |
| `Setup-Steps.md` | The same setup in very simple language. |

## Setting it up on a Windows PC from a clone of this repo

1. **Install Freefall 0.3.0 (or later) for Windows** from
   <https://github.com/walidboulanouar/freefall/releases> (the MSI). The toolkit reuses
   the signed Python brain that ships with it; Smart App Control can stay on.
2. **Install Ollama** (<https://ollama.com>) and pull the model:
   `ollama pull molmoweb2:9b` (6.6 GB) — optionally `ollama pull molmoweb2:4b` (3.4 GB, faster/weaker).
3. **Create the virtual environment** in the repo root (PowerShell, Python 3.11+):
   ```
   python -m venv .venv
   .venv\Scripts\python.exe -m pip install -e .
   ```
4. **Make the launcher yours** — copy `windows-local\` to a folder on your PATH (for
   example `%USERPROFILE%\freefall-tools`) or add `windows-local\` to your PATH, then:
   ```
   powershell -ExecutionPolicy Bypass -File windows-local\install-shortcuts.ps1
   ```
   `freefall-cli.ps1` finds the adapter's Python at `..\freefall-src\.venv` (workspace
   layout) or `..\.venv` (this folder inside the repo checkout) or uses
   `FREEFALL_CLI_PYTHON`; otherwise it falls back to the MSI brain.
5. **Check it:** `freefall doctor`, then
   `freefall run --text "Click the Windows Start button on the taskbar"` (dry run, 1–2 min).

Default provider: `ollama:molmoweb2:9b`, safety checker `local` (offline), dry-run
unless `--live`. To use OpenRouter's free cloud router (when its free vision pools are
healthy) run `Set-FreefallKey` → 8 or pass `--provider openrouter:openrouter/free`
(keeps `openrouter:openrouter/free` as the full model id).

### Cloud free models (optional)

With an `OPENROUTER_API_KEY` saved (`Set-FreefallKey` → 1 or 8), `openrouter:openrouter/free`
is OpenRouter's Free Models Router ($0). Its free vision pools were rate-limited or
unavailable for real screenshots during testing (NVIDIA 503 "content safety screening
is temporarily unavailable", Google Gemma 429), which is why the local MolmoWeb2 9B is
the default and `freefall-auto` falls back to it automatically.

## Tests

```
.venv\Scripts\python.exe -m pytest tests\test_provider_molmoweb.py -q     # 17 tests, offline
.venv\Scripts\python.exe -m pytest tests\test_providers.py -q             # existing provider tests
```

## Credits & licenses

- [Freefall](https://github.com/walidboulanouar/freefall) — MIT. This repo is a fork of it.
- [MolmoWeb2](https://github.com/allenai/molmoweb) by Ai2 — Apache 2.0; Ollama packaging at <https://ollama.com/library/molmoweb2>.
- The adapter follows Ai2's `agent/molmoweb2_vllm.py` (`build_action`) for the coordinate grid and action vocabulary.
