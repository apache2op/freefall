# Freefall — Super Simple Setup Steps 🪂

*Written 22 Dec 2026 · for Freefall 0.3.0 on this Windows PC*

---

## 1. What is Freefall?

Freefall is a little robot helper that lives inside your computer.

- You tell it what to do, like "Click the Start button."
- It looks at your screen, the way you look at a picture.
- It makes a plan: "First I will move the mouse here. Then I will click."
- It shows you the plan.
- If you say "go" (we call this **Live**), it really moves the mouse and types for you.
- It **always asks first** before it sends something, deletes something, or pays for something.
- If you press **Esc two times**, it stops right away.

That's it! It is like a small helper sitting next to you, pointing at the screen.

---

## 2. What is already done for you

| Done | What it means |
|---|---|
| ✅ Freefall is installed | It lives in the folder `C:\Program Files\Freefall` |
| ✅ Free brains are ready | `freefall` **and** `freefall-local` now both use **MolmoWeb2 9B**, a clever helper brain that lives inside your computer (free, private, great at finding buttons in pictures). |
| ✅ Your OpenRouter key is saved | It sits in a safe "secret box" on your computer. It is only used for the internet free brains (when they are awake). |
| ✅ Helper commands are made | `freefall`, `freefall-local`, `Set-FreefallKey` |
| ✅ Guides are written | This file, plus the grown-up guide `Freefall-Guide.md` |

You do **not** need to install anything again. Just follow the steps below.

---

## 3. Three words to know

- **Terminal** = a dark window where you type words to tell the computer what to do.
- **Command** = the words you type in the terminal.
- **Model** = the robot's brain. We picked a free brain.

---

## 4. Open the terminal

1. Press the **Windows key** on your keyboard (the key with the little window picture).
2. Type **Terminal** (or **PowerShell**).
3. Press **Enter**. A dark window opens. That is the terminal.
4. Click inside the dark window, so the computer listens to your typing.

**Even easier — you don't need the terminal at all!**

Look on your **Desktop** for a shortcut called **Freefall Local** (double-click it), or
search **Freefall Local** in the Start menu. It asks you *"What should Freefall do?"*.
Type your task, and it shows you the plan first. If the plan looks good, type `y` and it
does it for real.

There is also **Freefall Local (window)** in the Start menu. It opens a small window
with three buttons:

1. **1. Show plan (dry run)** — it only pretends and shows you the plan.
2. **2. Do it for real** — it asks you first, then really clicks.
3. **Stop** — stops it right away (like pressing Esc twice).

---

## 5. Check that Freefall is awake

Type this and press Enter:

```
freefall doctor
```

(`freefall-local doctor` does the same thing.)

You will see a list. Look for these lines:

- `ollama  reachable at http://localhost:11434/v1 (6 models)` → the brains inside your computer are awake. Good!
- `Configured: provider=ollama:molmoweb2:9b decider=local` → the smart helper brain (MolmoWeb2 9B) is chosen. Good!
- `Selected model: ollama:molmoweb2:9b (needs no key)` → it needs no key, because it lives on your computer. Good!
- At the end: `All good.` 🎉

(The list may mention **Voice** or a brain on port 8765. That is okay! Voice is only for
*talking* to Freefall — we *type* our words instead, with `--text`. And port 8765 on
this computer belongs to VLC, not Freefall.)

---

## 6. Step 1 — Let Freefall only PRETEND (Dry run)

This is the safe way to play. Freefall looks at your screen and makes a plan.
It shows you the plan. **It does not click or type anything.**

Type this and press Enter:

```
freefall run --text "Click the Windows Start button on the taskbar"
```

- It uses the helper brain inside your computer: **MolmoWeb2 9B**. It is very good at
  looking at a picture of your screen and finding the button you asked for.
- It is **free** and **private**. Nothing leaves your computer.
- It is **slow**: about **1.5 to 2 minutes** for one step. Be patient. ☕

If it works, you will see lines like `cmd 1.1 click 435 700 left` and `would post: ...`.
The word "would" means "I only pretend".

`freefall-local` (with `-local`) does the same thing as `freefall`. Both are great!

**The internet helpers are still asleep.** Long ago we also saved a free internet helper
(OpenRouter, through your key). It costs 0 dollars, but right now it is often busy or
taking a nap. If you ever try it and see `HTTP 429` or `HTTP 503`, that is why. Just use
`freefall` or `freefall-local`.

---

## 7. Step 2 — Meet your helpers

| Command | Where is its brain? | How fast? | How good? |
|---|---|---|---|
| `freefall` | Inside your computer (MolmoWeb2 9B) | about 1.5–2 minutes per step | finds buttons very well |
| `freefall-local` | Same as `freefall` | same | same |
| `freefall run --provider openrouter:openrouter/free` | On the internet (OpenRouter free brains) | seconds, when awake | good, but napping a lot right now |

There is also a faster, less careful brain inside your computer: MolmoWeb2 4B. You can
ask for it like this: `freefall run --provider ollama:molmoweb2:4b --text "…"`

Even shorter ways to ask in the terminal:

| What you type | What it does |
|---|---|
| `freefall-ask "Click the Windows Start button"` | shows the plan only (dry run) |
| `freefall-do "Click the Windows Start button"` | really does it (type `live` to say yes) |
| `freefall-auto run --text "…"` | tries the internet free helpers first; if they are napping, it uses the helper inside your computer |

If you want the shortcuts (Desktop and Start menu) back, type `install-shortcuts`.

---

## 8. Step 3 — Let Freefall really DO it (Live mode)

When you want to watch it really move the mouse and type, add `--live`:

```
freefall-local run --live --text "Click the Windows Start button on the taskbar"
```

1. It will warn you and ask you to type the word `live`.
2. Type `live` and press Enter.
3. Now wait. Your helper brain thinks for **1.5 to 2 minutes** before it does anything.
   Do not move the mouse while it is thinking!
4. Now watch! The mouse will move and click.
5. Want it to stop? Press **Esc twice**, fast (two times within 1 second).

Before going live, look at the dry-run answer: it shows you where the mouse *would*
go (`would post: mouse_move( ... )`). If the numbers look wrong, do not go live — ask
again in a different way.

When OpenRouter's free helpers wake up again, you can also use:

```
freefall run --live --text "Click the Windows Start button on the taskbar"
```

---

## 9. How to stop Freefall (please remember this!)

- **Esc, Esc** — press the Esc key two times, fast. Everything stops at once.
- **Ctrl + C** — press both keys together in the terminal. It stops too.
- Moving your mouse or typing something also tells it "stop".

---

## 10. Rules Freefall always follows to keep you safe

- It **asks you first** before sending a message, deleting something or paying.
- It never reads your passwords.
- It only sends your screen to the brain you picked. With `freefall-local`, nothing leaves your computer.
- It keeps a little diary of what it did: `C:\Users\Admin\.freefall\runs`.
  You can read the newest page by typing `freefall replay`.

---

## 11. Fun first things to ask (try a dry run first!)

Small and simple tasks work best. Say clearly *which* button you mean:

- "Click the Windows Start button on the taskbar" (the four blue squares)
- "Click the Google Chrome icon on the taskbar" (the round red-yellow-green-blue circle)
- "Open Notepad and type hello from Freefall" (try it live)
- "Scroll down"

Sometimes two icons look alike (for example the black Terminal icon and the blue
VS Code ribbon icon). The helper can pick the wrong one. Always try a dry run first!

---

## 12. If you want to change the brain or the key

Type this and press Enter:

```
Set-FreefallKey
```

A menu appears. Type a number and press Enter:

| Number | Brain | Cost |
|---|---|---|
| 1 | OpenRouter's smartest brain (best test scores) | costs money — needs OpenRouter credits |
| 8 | OpenRouter's **free** brains on the internet | free, but often napping right now |
| 6 | the simple brain inside your computer (qwen3.5) | free, slow, not as good at finding buttons |
| 7 | a pretend demo brain (dry run only) | free |

If it asks for a key and you already saved one, just press **Enter** to keep the saved key.

*Tip:* `Set-FreefallKey` changes what `freefall` uses. `freefall-local` always uses the
smart helper inside your computer (MolmoWeb2 9B), so you don't need to change anything
to use it.

---

## 13. When something looks weird (easy fixes)

| What you see | What to do |
|---|---|
| `HTTP 429` or `HTTP 503` | OpenRouter's internet brains are busy or napping. Use `freefall-local ...` instead, or try again later. |
| `freefall` is not recognized | Close the terminal and open a **NEW** one. |
| The brain inside the PC is slow | That is normal. It takes about 1.5 to 2 minutes for each step. |
| It clicks the wrong thing in live mode | Press **Esc twice** right away. Then try a smaller task, or do a dry run first. |
| It picks the wrong icon (like Terminal instead of VS Code) | Two icons look alike to it. Do a dry run first, and say exactly which one you mean ("the blue ribbon icon"). |
| The **Freefall** icon in the Start menu does not work | That is expected. See the next section. |

---

## 14. What does NOT work (yet) on this computer

- ❌ **The Start menu "Freefall" app and the `freefall-windows` command.**
  Windows has a guard called *Smart App Control*. It only lets in apps with a special
  "badge" (a signature). That helper app has no badge, so the guard says "no".
  We keep the guard on because it protects your computer.
  **Always use `freefall` or `freefall-local` in the terminal instead.**
- ❌ **Talking to it (voice).** Voice is not set up. We type our tasks with `--text`.
- ❌ **OpenRouter's free brains, right now.** They are rate-limited or down on
  OpenRouter's side at the moment. Try again later — it costs 0 dollars.
- ℹ️ **The helper brain inside the PC is slow.** About 1.5–2 minutes for each step.
  It is very careful at finding buttons, just slow.
- ℹ️ **It does one action at a time.** A job with 3 steps can take 5 minutes or more.

---

## 15. Where everything lives (for grown-ups)

| Thing | Where |
|---|---|
| Freefall program | `C:\Program Files\Freefall` |
| Your commands (`freefall`, `freefall-local`, `Set-FreefallKey`) | `C:\Users\Admin\Documents\Default Project\freefall` |
| The smarter helper (a patched copy of Freefall + MolmoWeb2 adapter) | `C:\Users\Admin\Documents\Default Project\freefall-src` |
| Your settings | `C:\Users\Admin\.config\freefall\config.toml` |
| Your diary (logs) | `C:\Users\Admin\.freefall\runs` |
| Your OpenRouter key | saved as `OPENROUTER_API_KEY` in your user environment (not in a file) |
| The grown-up guide | `Freefall-Guide.md` in the same folder as this file |

---

## 16. How to say "bye-bye" (uninstall)

1. Press the **Windows key**, type **Installed apps**, press Enter.
2. Find **Freefall**, click the three dots `...`, click **Uninstall**.
3. Grown-ups: the full clean-up list is in `Freefall-Guide.md`, section 9.

---

## The whole thing in three lines

```
freefall-local run --text "Click the Windows Start button"           ← pretend (dry run)
freefall-local run --live --text "Click the Windows Start button"    ← really do it
Esc, Esc                                                              ← stop!
```
