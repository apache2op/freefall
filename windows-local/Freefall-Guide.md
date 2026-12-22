# Freefall on this PC — setup notes and guide

*Installed 22 Dec 2026 · Freefall 0.3.0 (release of 17 Dec 2026) · Windows 11 x64*

Freefall is an open-source voice + screen agent: it looks at your screen, plans the
clicks and keys for a task you type or say, shows you what it is about to do, and —
in live mode — does it. Safety rules always ask before sending, deleting, paying or
entering credentials, and **Esc twice** stops everything.

**Current setup:**
- `freefall` and `freefall-local` → **patched Freefall + Ai2 MolmoWeb2 9B on this PC** (free, private, the most accurate free model tested here; ~75–110 s per step). This is the default planner.
- OpenRouter key saved for later; its cloud free router (`openrouter:openrouter/free`) is still flaky/down upstream and is not the default.
- Safety checker = offline `local`; Smart App Control left on.

---

## 1. What is installed

| Item | Where / status |
|---|---|
| Installer | `Freefall-windows-x64.msi` (30.9 MB) from the [v0.3.0 release](https://github.com/walidboulanouar/freefall/releases/tag/v0.3.0). SHA-256 checked against the release `SHA256SUMS`: **match**. The MSI is not code-signed. |
| Program files | `C:\Program Files\Freefall\` (bundled Python 3.13 brain, `bin\`, launchers) |
| Uninstall entry | Settings → Apps → Installed apps → **Freefall 0.3.0** |
| Start Menu entry | **Freefall** — blocked on this PC, do not use (see Smart App Control below) |
| `freefall` command | `freefall\freefall.cmd` on your user PATH. Runs the **patched** brain in `freefall-src\` (falls back to the MSI brain if that folder is missing) with the config provider = `ollama:molmoweb2:9b`. |
| `freefall-local` command | `freefall\freefall-local.cmd`. Same thing explicitly: patched brain + `ollama:molmoweb2:9b`. |
| `Set-FreefallKey` command | `freefall\Set-FreefallKey.cmd`: switch provider / replace the key. Reuses a saved OpenRouter key if you press Enter. |
| OpenRouter key | Saved as user env var `OPENROUTER_API_KEY` (never in `config.toml` or logs). OpenRouter: limit **$3**, used $0, credits $0 → `:free` models only. |
| Config file | `C:\Users\Admin\.config\freefall\config.toml` → `provider = "ollama:molmoweb2:9b"`, `decider = "local"` |
| Patched source | `C:\Users\Admin\Documents\Default Project\freefall-src\` — shallow clone of the Freefall repo (MIT, at `main` `67d3757`) + a small **MolmoWeb2 adapter** + its own `.venv`. Used by both `freefall` and `freefall-local`. |
| Ollama models | `molmoweb2:9b` (6.6 GB, new, `freefall-local` default), `molmoweb2:4b` (3.4 GB), `qwen3.5:4b`, `qwen3.5:2b`, `qwen3.5:0.8b`, `qwen3:4b` (no vision) |
| Run logs | `C:\Users\Admin\.freefall\runs\*.jsonl` (view with `freefall replay`) |

### The Smart App Control limitation

The MSI also installs a native client, `C:\Program Files\Freefall\bin\freefall-windows.exe`,
which the Start Menu entry and the `freefall-windows` command use. That file is
**unsigned**, and this PC has **Smart App Control** in enforcement mode, so Windows
blocks it. Smart App Control stays **on** (turning it off is one-way and reduces
protection). So:

- **Do not use the Start Menu "Freefall" entry or `freefall-windows`** — they fail.
  Building the client from source would not help: an unsigned build is blocked the
  same way.
- **Use `freefall` / `freefall-local`** instead. They run the Python brain (signed
  Python, allowed by Windows), which does real screen capture and, with `--live`,
  real mouse/keyboard input. Everything below uses them.

---

## 2. Quick start

Open a **new** terminal (Windows Terminal, PowerShell or CMD) and check:

```powershell
freefall doctor
```

Expected: `ollama reachable at http://localhost:11434/v1 (6 models)`,
`Configured: provider=ollama:molmoweb2:9b decider=local`,
`Selected model: ollama:molmoweb2:9b (needs no key)` and `All good.`

### Try it — dry run (plans only, clicks nothing)

```powershell
freefall run --text "Click the Windows Start button on the taskbar"
```

(`freefall-local run --text "…"` is identical.) A local 9B model takes roughly
**75–110 s per step** on this CPU; a one-step task like this finishes in about
1.5–2 minutes. You should see something like:

```
cmd 1.1  click 435 700 left
  would post: mouse_move(653.2,1050.8) mouse_down(653.2,1050.8) left mouse_up(653.2,1050.8) left
```

### Live run (really clicks/types)

```powershell
freefall run --live --text "Click the Windows Start button on the taskbar"
```

`--live` warns you and asks you to type `live` (or pass `--yes-live`). **Esc twice**
stops everything; moving the mouse or typing interrupts the agent while it acts.

### Ways to run, at a glance

| Command | Planner | Cost | Speed | Status |
|---|---|---|---|---|
| `freefall run --text "…"` (or `freefall-local`) | `ollama:molmoweb2:9b` (on-device, via the adapter) — **default** | $0, private | ~75–110 s/step | **Most accurate free option here.** Verified dry runs (Start, Chrome, File Explorer icons within 5–7 px). |
| `freefall run --provider ollama:molmoweb2:4b --text "…"` | MolmoWeb2 4B (faster, weaker) | $0, private | ~45–70 s/step | Works; aim is noticeably worse (see section 5). |
| `freefall run --provider openrouter:openrouter/free --text "…"` | OpenRouter's cloud Free Models Router (uses the saved key) | $0 (key's $3 limit untouched) | seconds when up | **Flaky right now:** router hits NVIDIA's 503 ("content safety screening is temporarily unavailable") for real screenshots; Gemma free pool returns 429. Retry later. |

---

## 3. Everyday commands

| What | Command |
|---|---|
| Dry run (default: accurate local free model) | `freefall run --text "Click the Google Chrome icon on the taskbar"` |
| Live run | `freefall run --live --text "Click the Windows Start button"` |
| Live without the "type live" prompt | add `--yes-live` |
| Limit the number of model turns | add `--max-turns 3` (default 6 dry-run, 10 live) |
| Faster, weaker local model for one run | `freefall run --provider ollama:molmoweb2:4b --text "…"` |
| Cloud free router (when OpenRouter's free pools are healthy) | `freefall run --provider openrouter:openrouter/free --text "…"` (add `--live` to act) |
| Offline scripted demo (no model) | `freefall run --provider fake:demo --decider local --text "hi"` |
| Setup check | `freefall doctor` |
| Review the newest run | `freefall replay` (or `freefall replay <file.jsonl>`) |
| All options | `freefall --help`, `freefall run --help` |

**Stopping it:** press **Esc twice** within one second (stops everything and releases
any held key or mouse button), or **Ctrl+C** in the terminal. Moving the mouse or
typing also pauses the agent while it is acting.

**Reading the output:** each line shows the command (`click 630 698 left`,
`type "…"`, `press ctrl+l`, `scroll 640 360 0 360`, `done "…"`), whether the safety
gate allowed it or asked for confirmation (`gate: allow` / `gate: confirm`), and a
timing table per step. Logs are JSONL files in `C:\Users\Admin\.freefall\runs\`.

### Live mode — what to expect

- `--live` first prints a warning and asks you to type `live` (skip with `--yes-live`).
- It moves the real mouse and types real keys, and can act in elevated (administrator)
  windows only if Freefall runs as administrator.
- It refuses `--no-tap` on Windows and refuses scripted `fake:` models.
- The safety gate asks before sending, deleting, paying or entering credentials — keep
  the terminal visible.
- **Recommended first live test:** check the dry run's target line first, then run it
  live while watching. Do not move the mouse while it is thinking.

### Easy access: shortcuts, a window, and one-line tasks

You rarely need to type `freefall run --text …` by hand:

| How | What it does |
|---|---|
| **Desktop / Start Menu "Freefall Local"** (also `freefall-chat`) | Friendly launcher: asks *"What should Freefall do?"*, shows the dry-run plan (clicks nothing), then asks *"Do it for real? [y/N]"*. If you say `y` it runs live (it plans again, 1–2 min per step). Press Enter on an empty line to quit. |
| **Start Menu "Freefall Local (window)"** (also `freefall-gui`) | A small window: type the task, **1. Show plan (dry run)** → watch the plan stream in; **2. Do it for real** (asks to confirm) → runs live; **Stop** cancels the running task. No console window. |
| `freefall-ask "Click the Windows Start button"` | One-line dry run: joins the words into the task, shows the plan. |
| `freefall-do "Click the Windows Start button"` | One-line live run: same as `freefall run --live --text …` — it warns you and asks you to type `live`. |
| `freefall-auto run --text "…" [--live]` | **Cloud-first with automatic fallback:** tries OpenRouter's free cloud models first (seconds per step when they are up); if they fail before any command ran (HTTP 429/503, missing key…), retries the same task with local MolmoWeb2 9B. Safe to use with `--live` too, because it only retries when 0 commands ran. |
| `install-shortcuts` | Re-creates the Start Menu shortcuts (*Freefall Local*, *Freefall Local (window)*) and the Desktop shortcut (*Freefall Local*). Pass `-NoDesktop` to skip the desktop one. |

Notes: `freefall-chat`, `freefall-ask` and `freefall-do` accept extra `run` flags
after the task or when the first argument starts with `--` (for example
`freefall-ask --provider ollama:molmoweb2:4b --text "…"`). The GUI and chat
shortcuts use the Freefall icon from the installed MSI. If you move this folder,
run `install-shortcuts` again.

---

## 4. Models and privacy

- **Format:** `--provider vendor:model`. Vendors: `openrouter`, `openai`, `anthropic`,
  `gemini`, `deepseek`, `ollama` / `lmstudio` / `vllm` / `openai-compatible` (local
  servers), `chatgpt` (needs Codex CLI, not installed). Ollama is at
  `http://localhost:11434` (6 models installed).
- **What leaves this PC:** with `freefall-local`, **nothing** — the screenshot and task
  go to Ollama on this machine. With `freefall` (OpenRouter), each planning turn sends
  a screenshot of your primary display (≤1280 px wide, JPEG) + task text to OpenRouter,
  which forwards it to a free model provider; check
  <https://openrouter.ai/settings/privacy> for whether free endpoints may log/train.
  There is no telemetry; timing logs stay in `C:\Users\Admin\.freefall\runs\`.
- **Consent note:** unlike the native Windows client, the Python CLI has no separate
  consent prompt — the first frame goes out as soon as you run a task, so only use a
  provider you are comfortable sending your screen to.
- **Safety checker (`decider`):** `local` (offline heuristics, no key). Confirmations
  before sending, deleting, paying or credentials still apply.
- **Key storage:** user env var `OPENROUTER_API_KEY` (`HKCU\Environment`);
  `freefall.cmd` loads it in every terminal. Freefall never writes it to a file.
- **Benchmark note (paid models, for reference):** `openai:gpt-6-luna` and
  `openrouter:anthropic/claude-haiku-5.5` scored 87% success / 100% safety (~3.4–3.8 s
  per task); `openrouter:google/gemini-3.1-flash-lite` scored 67% / 67%. Free models
  were not in the published benchmark.

---

## 5. Local models and how accuracy was improved

### The problem we measured

The original local model (`qwen3.5:4b` via Freefall's own prompt) was slow **and**
mis-aimed: asked to click the Windows Start button, it clicked the **Search box**
instead (about 100 px off in the 1280×720 frame). Freefall's prompt asks models to
answer in Freefall command lines with pixel coordinates; small general VLMs are weak
at that.

### What we changed (patched Freefall source, `freefall-src\`)

Freefall already instructs models, runs a safety gate and executes commands; the gap
was the model's "language" and its training format. So we cloned the repo (not a
GitHub fork — a local shallow clone) and added a small adapter:

- **New file:** `src/freefall/providers/molmoweb.py` — a `MolmoWebProvider`.
- **Hook:** `src/freefall/providers/openai_compatible.py` (`create()`): Ollama models
  named `molmoweb*` use the adapter.
- **What the adapter does:**
  1. Sends MolmoWeb2 its **native conversation format** (system `molmoweb`; first user
     turn = the task + screenshot; later turns = a short observation + "Here is the
     next screenshot. Think about what to do next."; the model's previous raw replies
     are kept as assistant turns). Temperature 0.
  2. Translates each `computer_use` tool call (0–1000 grid) into a Freefall command in
     frame pixels: `left_click`/`click` → `click X Y left`, `right_click`,
     `double_click`, `triple_click`, `key` → `press …`, `type "…"`, `scroll`
     (positive-up → DY), `wait`, `terminate` → `done "…"`. Tolerant of the naming
     variants the model actually emits (`click`, `left`, `double click`, `press`, …).
  3. If the model instead answers in Freefall command lines, passes the lines from its
     final answer through (deduplicated, max 6).
- **Unchanged:** Freefall's safety gate, confirmations, dry-run/live executor, logging.
  `visit_url` / `history_back` are dropped (the terminal runner has no app client to
  open links).

### Measured results (22 Dec, 1920×1080 screen → 1280×720 frame; targets: taskbar icons)

| Model / prompt | Start (430, 699) | Chrome (627, 699) | File Explorer (556, 699) | VS Code (704, 699) | Time per step |
|---|---|---|---|---|---|
| `qwen3.5:4b`, Freefall prompt (old default) | ✗ Search box (529, 698) | — | — | — | ~65 s |
| `molmoweb2:4b`, Freefall prompt + tool-call adapter | ✓ (430, 700) | ~ +23 px | +12 px | ✗ Terminal icon (−50 px) | 65–105 s |
| `molmoweb2:9b`, Freefall prompt | ✓ (430, 700) | ~ 8 px | ✓ 1.4 px (but rambled: 9 commands, 220 s) | ✓ (705, 700) | 108–220 s |
| `molmoweb2:4b`, **native format** (adapter) | ~ 10 px (on icon edge) | ✗ +13 px (just off) | ~ 7 px (edge) | ✗ (107, 700) | 45–70 s |
| **`molmoweb2:9b`, native format (adapter) — `freefall-local` default** | **✓ 6 px** | **✓ 5 px** | **✓ 6 px** | ✗ Terminal icon (−44 px) in native run; ✓ in one Freefall-prompt run | **75–110 s** |
| `openrouter:openrouter/free` (cloud) | — | — | — | — | failing upstream (503/429) |

*"✓ n px" = click lands on the icon, error in frame pixels (×1.5 for physical px).
Task list is small and the desktop layout was fixed, so treat this as a directional
signal, not a benchmark.*

### Using the models

- `freefall` / `freefall-local` → `ollama:molmoweb2:9b` (native adapter). Default and recommended.
- `freefall run --provider ollama:molmoweb2:4b --text "…"` → faster, weaker.
- `freefall run --provider ollama:qwen3.5:2b --text "…"` → uses the plain Freefall
  prompt (not adapted to MolmoWeb2), weak aim.
- Older models still installed: `qwen3.5:4b` (3.3 GB), `qwen3.5:2b` (2.7 GB),
  `qwen3.5:0.8b` (1.3 GB), `qwen3:4b` (no vision). Remove any with
  `ollama rm <name>`.

### Honest limits

- **One action per turn** and 75–110 s per step: a 3-step task takes 4–6 minutes.
- **Icon identification can still slip** on lookalike icons (VS Code vs Windows
  Terminal on this taskbar); the coordinates it does choose are precise (~5–7 px).
- **Thinking text:** the 9B model runs with its thinking on; the adapter ignores it.
- **No overlay, no voice, no Background/Private mode:** those live in the native
  `freefall-windows.exe` client, blocked here by Smart App Control.
- The adapter is a local patch, not merged upstream; re-check it if you update
  `freefall-src` (`git -C freefall-src diff`).

---

## 6. Voice (push to talk) — not set up

Text tasks need nothing extra. Push-to-talk voice (`--voice` / `--voice-file`) needs
a speech-to-text backend, which is why `doctor` lists one "To fix" for Voice:
a hosted key (`openai:gpt-4o-mini-transcribe` with an OpenAI key, or `deepseek:asr`
with a DeepSeek key) or an on-device speech model (not set up in this build). Optional
and unrelated to `--text` tasks.

---

## 7. Files in the workspace and changes to your account

| Path | Purpose |
|---|---|
| `freefall\freefall.cmd` / `freefall-cli.ps1` | `freefall` command. Uses the patched checkout's Python (`freefall-src\.venv`, for the MolmoWeb2 adapter) when present, else the bundled MSI brain; loads keys/`FREEFALL_*` from your user env; keeps logs in `C:\Users\Admin\.freefall\runs`; makes `freefall replay` read that folder. |
| `freefall\freefall-local.cmd` | `freefall-local` command: explicitly sets `FREEFALL_CLI_PYTHON` to `freefall-src\.venv\Scripts\python.exe` and `FREEFALL_PROVIDER=ollama:molmoweb2:9b`, then calls `freefall.cmd` (same result as `freefall` by default). |
| `freefall\freefall-chat.cmd` / `.ps1` | `freefall-chat` and the "Freefall Local" shortcut: asks for a task, shows the dry-run plan, asks "Do it for real? [y/N]", then runs it live if you say yes. |
| `freefall\freefall-ask.cmd`, `freefall-do.cmd`, `freefall-task.ps1` | One-line tasks: `freefall-ask "…"` = dry run; `freefall-do "…"` = live (asks you to type `live`). |
| `freefall\freefall-gui.cmd` / `.ps1`, `freefall-gui-run.ps1` | "Freefall Local (window)": task box, "1. Show plan (dry run)", "2. Do it for real", "Stop", and a live output pane. |
| `freefall\freefall-auto.cmd` / `.ps1` | `freefall-auto run --text "…"`: OpenRouter free cloud first; if it fails before any command ran, retries the same task with local MolmoWeb2 9B. |
| `freefall\install-shortcuts.cmd` / `.ps1` | Creates the Start Menu shortcuts "Freefall Local" and "Freefall Local (window)" and the Desktop shortcut "Freefall Local". |
| `freefall\Set-FreefallKey.cmd` / `set-freefall-key.ps1` | Interactive provider + API-key setup (hidden input), writes `config.toml`. |
| `freefall\Freefall-Guide.md`, `freefall\Setup-Steps.md` | This guide; the kid-simple version. |
| `freefall-src\` | Shallow clone of `walidboulanouar/freefall` (MIT) with the MolmoWeb2 adapter (`src\freefall\providers\molmoweb.py`, hook in `openai_compatible.py`) and its own `.venv`. Not on PATH. |

**Changes made:** MSI install (Program Files, Start Menu shortcut, machine PATH entries
`freefall-brain` / `freefall-windows`), `freefall\` on **user PATH**, user env var
`OPENROUTER_API_KEY`, `C:\Users\Admin\.config\freefall\config.toml`, Ollama models
`molmoweb2:4b` and `molmoweb2:9b` pulled, `freefall-src\` cloned + `.venv` installed,
Start Menu shortcuts "Freefall Local" and "Freefall Local (window)" + Desktop shortcut
"Freefall Local" created. Smart App Control untouched.

---

## 8. Troubleshooting

| Symptom | Fix |
|---|---|
| `error … HTTP 429/503 … Try again in a minute or pick another model` (with `freefall`) | OpenRouter's free vision models are rate-limited/down upstream. Use `freefall-local` instead (works offline), or retry later. |
| `freefall-local` is slow | Expected: 75–110 s per step with MolmoWeb2 9B on this CPU. Use `--max-turns 1` for quick tests, or `--provider ollama:molmoweb2:4b` for speed. |
| Wrong icon clicked (e.g. Terminal instead of VS Code) | Model confused lookalike icons. Do a dry run first to see the predicted coordinate; be specific ("the blue ribbon icon to the right of the terminal icon"); or keep a simpler taskbar. |
| `freefall` / `freefall-local` says provider `ollama:molmoweb2:9b` but behaves like the old brain | Check `freefall-src\.venv\Scripts\python.exe` exists (the launcher falls back to the bundled Python if not — the bundled brain has no MolmoWeb2 adapter). |
| `freefall` / `freefall-local` not recognized | Open a **new** terminal (PATH changed after setup). |
| Start Menu **Freefall** fails or `freefall-windows` is blocked | Expected (Smart App Control blocks the unsigned client). Use `freefall` / `freefall-local`. |
| `doctor` says "Brain on 127.0.0.1:8765: running" | Port 8765 on this PC belongs to **VLC**. Harmless; the CLI needs no brain server. To run the server anyway: `freefall-brain.cmd --port 8799`. |
| `doctor` lists a **Voice** fix | Only matters for push-to-talk; text tasks work. |
| Live run won't start | Don't pass `--no-tap`; `fake:` models can't run live; run as administrator if the target app is elevated. |

---

## 9. Updating and uninstalling

**Update Freefall:** download the newest `Freefall-windows-x64.msi` from
<https://github.com/walidboulanouar/freefall/releases> (verify SHA-256 against
`SHA256SUMS`) and run it — it upgrades in place. A future signed client would lift the
Smart App Control block. `freefall-src` stays on 0.3.0 unless you pull it:
`git -C freefall-src pull --depth 1` (the adapter files are untracked, so a pull keeps
them; re-hook `openai_compatible.create` if upstream changes it).

**Uninstall Freefall:**

```powershell
MsiExec.exe /X{6953097F-E358-4176-AFEF-A6D85E85E0F5}
```

or Settings → Apps → Installed apps → Freefall → Uninstall. Optional leftovers:

- Remove `C:\Users\Admin\Documents\Default Project\freefall` from your user PATH; delete
  `freefall\` and `freefall-src\`.
- Delete `C:\Users\Admin\.config\freefall` and `C:\Users\Admin\.freefall`.
- Remove the saved key: `[Environment]::SetEnvironmentVariable('OPENROUTER_API_KEY', $null, 'User')`.
- Optional: free disk space by removing Ollama models: `ollama rm molmoweb2:9b molmoweb2:4b`
  (and the older `qwen3.5` models if you don't use them).

---

## 10. Upstream status (checked 22 Dec 2026)

Snapshot of `github.com/walidboulanouar/freefall` when this guide was last updated:

- **Latest release:** v0.3.0 (17 Dec 2026). No newer release or pre-release; tags: v0.1.0, v0.2.0, v0.3.0. Only branch with work: `main` (plus dependabot branches).
- **Latest `main` commit:** `67d3757` (18 Dec 2026) — *"Background open tells the model the app stays behind; an everyday requests bench"*. Our `freefall-src` checkout is exactly this commit. Commits after v0.3.0: `2a563a4` (a run whose every line is refused stops after three turns), `6557f21` (Rust gate parity), `7b05b12` (Windows deny check sees through shell obfuscation; instant scroll / Background keys wait for the screen), `67d3757`, plus docs/CI fixes. None of them is a released MSI yet, and none makes the Windows client signed.
- **CI on `main`:** the run for `67d3757` **failed** in the `python-windows` job (`Tests (Windows)` step, exit 1); the other jobs (msi, install, rust-windows, python-macos/ubuntu, swift, lint, audit, …) passed. The previous commit `7b05b12` was fully green.
- **Windows is still a preview.** `clients/windows/README.md` is identical to v0.3.0: the native client is unsigned; **Drive mode is refused** (no consent UI in the headless binary; open proposal #2816 / PR #2869 adds `--live --mode drive` consent and a per-user installer); `--private WindowsTerminal` / `ApplicationFrameHost` are refused.
- **Open issue that matches this PC:** **#1826** — *Windows v0.3.0: Start menu entry fails with exit code 1073751882 because Smart App Control blocks the unsigned freefall-windows.exe* (opened 17 Dec, 3 comments). A contributor is working on a clearer launcher message ("Windows may have blocked the unsigned client… Smart App Control has no per-app override"); signing "stays with the maintainer". So the native client stays blocked here for now.
- **Other live Windows issues (22 Dec):** #2809 (*"type hello" returns ok=true but types nothing* — confirmed as a v0.3.0 gap: Background typing goes to the outer window when another window is in front; typing with a space can be refused when focus is unknown; follow-up PR #2827 makes it report "stopped" instead of "done" when nothing appears), #2404 / #1155 (same family), #863 (Background/Private modes return `off_target_window`), #1295 (send `client.state` with target keyboard focus on Windows — open PR), #2702 (full-duplex voice native app request), #2753 (always-on-top command bar interest check), #1510 (MCP observe lacks element tables on Windows/Linux), #63 (Windows and Linux: help wanted). Open issues with "Windows" in the title: 64; open PRs with "Windows" in the title: ~324.
- **Repo pulse:** ~39.5k stars, ~6.6k forks, ~2.4k open issues+PRs. External PRs are not merged as-is: maintainers port changes into their own tree (see README "How we review contributions").
- **Free OpenRouter vision models:** still failing for real screenshots on 22 Dec (router → NVIDIA 503 "content safety screening is temporarily unavailable"; Gemma free pool 429); one tiny-image probe succeeded via Google AI Studio. Not usable as the default yet.
- **Bottom line for this PC:** the patched local route (`freefall` / `freefall-local` → MolmoWeb2 9B) is the working, accurate, free option. Worth re-checking the repo for a v0.3.1 release or a signed Windows client; if #1826/#2816/#2827 land, the native client experience may change.

---

## 11. Links

- Freefall repo & README: <https://github.com/walidboulanouar/freefall> · Releases: <https://github.com/walidboulanouar/freefall/releases> · Issues: <https://github.com/walidboulanouar/freefall/issues> · Website: <https://freefall.run> · MIT license
- Key upstream items: [#1826 Smart App Control block](https://github.com/walidboulanouar/freefall/issues/1826) · [#2809 Windows typing](https://github.com/walidboulanouar/freefall/issues/2809) · [#2827](https://github.com/walidboulanouar/freefall/pull/2827) · [#2816 / #2869 Drive consent](https://github.com/walidboulanouar/freefall/issues/2816) · [#1295 client.state/focus](https://github.com/walidboulanouar/freefall/pull/1295)
- MolmoWeb2 (Ai2, Apache 2.0): <https://ollama.com/library/molmoweb2> · <https://github.com/allenai/molmoweb>
- Ollama: <https://ollama.com> · OpenRouter keys & privacy: <https://openrouter.ai/settings/keys> · <https://openrouter.ai/settings/privacy>
