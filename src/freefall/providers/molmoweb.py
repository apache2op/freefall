"""MolmoWeb2 on Ollama: Ai2's browser-agent format <-> Freefall's command lines.

Ai2's MolmoWeb2 browser agents (https://github.com/allenai/molmoweb, Apache 2.0;
`ollama pull molmoweb2:4b` / `:9b`) are trained on one conversation shape
(agent/molmoweb2_vllm.py):

  - system message "molmoweb"
  - first user turn: the task goal, with the screenshot
  - later user turns: observation text + "Here is the next screenshot. Think about
    what to do next.", screenshot only on the newest user turn
  - assistant turns: a short thought, then one tool call on a 0-1000 grid:

        <tool_call>
        {"name": "computer_use", "arguments": {"action": "left_click", "coordinate": [335.9, 972.2]}}
        </tool_call>

This provider sends that native shape (the goal and Freefall's feedback are taken
from Freefall's user message) and rewrites each computer_use call as the matching
Freefall command in pixels of the frame the model was shown, so Freefall's safety
gate and executor handle the action. If the model answers in Freefall command
lines instead (it sometimes does), the lines after its last thought are passed
through.

Actions: left_click / click, right_click, double_click, triple_click, key, type,
scroll, wait, terminate. `visit_url` and `history_back` are browser-only and are
skipped: the terminal runner does not open links or drive a browser tab.
"""

from __future__ import annotations

import json
import os
import re
import sys
from typing import AsyncIterator, Sequence

from ..act.keys import normalize_key
from ..commands import quote
from .base import Frame, Message, ToolSpec
from .openai_compatible import OLLAMA_THINK_OFF, OpenAICompatibleProvider

SYSTEM_MESSAGE = "molmoweb"
USER_MESSAGE = "Here is the next screenshot. Think about what to do next."
_TOOL_CALL_RE = re.compile(r"<tool_call>\s*(.*?)\s*</tool_call>", re.DOTALL)
DISPLAY_SIZE = 1000.0  # the model's coordinate grid (0-1000 over the screenshot)
WAIT_MS = 2000  # MolmoWeb2's `wait` carries no duration; Freefall's needs one
MAX_STEPS_IN_CONTEXT = 30  # as in Ai2's MolmoWeb2VLLMAgent (MAX_PAST_STEPS)

# Playwright-style key names (allenai/molmoweb extension/actions.js) -> Freefall
# key names. Single characters pass through when Freefall knows them; a chord
# with any unknown key is dropped rather than sent as a broken press.
_KEYS: dict[str, str] = {
    "enter": "return",
    "return": "return",
    "numpadenter": "return",
    "escape": "escape",
    "backspace": "delete",
    "delete": "forwarddelete",
    "del": "forwarddelete",
    "forwarddelete": "forwarddelete",
    "tab": "tab",
    "space": "space",
    " ": "space",
    "home": "home",
    "end": "end",
    "pageup": "pageup",
    "pagedown": "pagedown",
    "arrowup": "up",
    "arrowdown": "down",
    "arrowleft": "left",
    "arrowright": "right",
    "capslock": "capslock",
    "control": "ctrl",
    "ctrl": "ctrl",
    "controlormeta": "ctrl",
    "shift": "shift",
    "alt": "alt",
    "option": "alt",
    "meta": "win",
    "command": "win",
    "cmd": "win",
    "super": "win",
    "win": "win",
    "backslash": "\\",
    "slash": "/",
    "comma": ",",
    "period": ".",
    "minus": "-",
    "equal": "=",
    "semicolon": ";",
    "quote": "'",
    "backtick": "`",
    "bracketleft": "[",
    "bracketright": "]",
    **{f"numpad{i}": str(i) for i in range(10)},
    **{f"f{i}": f"f{i}" for i in range(1, 13)},
}


def _key_token(name: str) -> str | None:
    """One key of a chord as a Freefall key name, or None if Freefall cannot press it."""
    k = name.strip().lower()
    if not k:
        return None
    if len(k) == 1:
        return k if normalize_key(k) else None
    mapped = _KEYS.get(k)
    if mapped and normalize_key(mapped):
        return mapped
    return None


def _grid_to_px(x: object, y: object, width: int, height: int) -> tuple[int, int] | None:
    """0-1000 grid point -> frame pixel, clamped to the frame like Ai2's build_action."""
    try:
        gx, gy = float(x), float(y)  # type: ignore[arg-type]
    except (TypeError, ValueError):
        return None
    px = max(0, min(width - 1, round(gx * width / DISPLAY_SIZE)))
    py = max(0, min(height - 1, round(gy * height / DISPLAY_SIZE)))
    return px, py


def _norm_action(action: object) -> str:
    """Action name normalized to Ai2's build_action vocabulary, with the variants
    MolmoWeb2 actually emits ("click", "double click", "press", ...) folded in."""
    a = re.sub(r"[\s\-]+", "_", str(action or "").strip().lower())
    return {
        "click": "left_click",
        "leftclick": "left_click",
        "left": "left_click",
        "rightclick": "right_click",
        "right": "right_click",
        "doubleclick": "double_click",
        "double": "double_click",
        "dblclick": "double_click",
        "tripleclick": "triple_click",
        "typing": "type",
        "write": "type",
        "input": "type",
        "press": "key",
        "hotkey": "key",
        "keypress": "key",
        "key_press": "key",
        "sleep": "wait",
        "pause": "wait",
        "finish": "terminate",
        "done": "terminate",
        "answer": "terminate",
    }.get(a, a)


def _coord(args: dict) -> tuple[object, object] | None:
    """(x, y) from whichever coordinate shape the model used."""
    c = args.get("coordinate", args.get("coordinates", args.get("point", args.get("position"))))
    if isinstance(c, dict):
        return c.get("x"), c.get("y")
    if isinstance(c, (list, tuple)) and len(c) >= 2:
        return c[0], c[1]
    if isinstance(c, str):
        nums = re.findall(r"-?\d+(?:\.\d+)?", c)
        if len(nums) >= 2:
            return nums[0], nums[1]
    if "x" in args and "y" in args:
        return args.get("x"), args.get("y")
    return None


def _one(args: dict, width: int, height: int) -> str | None:
    """The Freefall command line for one computer_use `arguments` object, or None."""
    action = _norm_action(args.get("action"))
    if action in ("left_click", "right_click", "double_click", "triple_click"):
        xy = _coord(args)
        if xy is None:
            return None
        pt = _grid_to_px(xy[0], xy[1], width, height)
        if pt is None:
            return None
        if action == "double_click":
            return f"double {pt[0]} {pt[1]}"
        if action == "triple_click":
            return f"click {pt[0]} {pt[1]} left x3"
        side = "right" if action == "right_click" else "left"
        return f"click {pt[0]} {pt[1]} {side}"
    if action == "type":
        text = args.get("text")
        if text is None:
            text = args.get("content", args.get("value", ""))
        text = str(text)
        return f"type {quote(text)}" if text else None
    if action == "key":
        keys = args.get("keys", args.get("key", args.get("text")))
        if isinstance(keys, str):
            keys = [keys]
        if not isinstance(keys, (list, tuple)) or not keys:
            return None
        tokens: list[str] = []
        for k in keys:
            for part in str(k).split("+"):
                token = _key_token(part)
                if token is None:
                    return None
                tokens.append(token)
        return "press " + "+".join(tokens) if tokens else None
    if action == "scroll":
        try:
            pixels = float(args.get("pixels", args.get("amount", 0)))
        except (TypeError, ValueError):
            return None
        # MolmoWeb2: positive `pixels` scrolls up. Freefall: DY > 0 scrolls down.
        dy = -round(pixels * height / DISPLAY_SIZE)
        if dy == 0:
            return None
        return f"scroll {width // 2} {height // 2} 0 {dy}"
    if action == "wait":
        return f"wait {WAIT_MS}"
    if action == "terminate":
        answer = args.get("answer", args.get("text", args.get("summary", "")))
        answer = str(answer or "").strip()
        return f"done {quote(answer or 'task finished')}"
    return None


def _args_of(call: dict) -> dict | None:
    for key in ("arguments", "parameters", "args", "input"):
        args = call.get(key)
        if isinstance(args, str):
            try:
                args = json.loads(args)
            except ValueError:
                continue
        if isinstance(args, dict):
            return args
    return None


def _calls(raw: str):
    """JSON objects of the reply's tool calls. Tagged <tool_call> blocks first; if the
    model dropped the tags, any JSON object in the text (e.g. a bare computer_use call)."""
    blocks = _TOOL_CALL_RE.findall(raw or "")
    if blocks:
        for block in blocks:
            try:
                yield json.loads(block)
            except ValueError:
                continue
        return
    decoder = json.JSONDecoder()
    i = 0
    while True:
        j = raw.find("{", i)
        if j < 0:
            return
        try:
            obj, end = decoder.raw_decode(raw, j)
        except ValueError:
            i = j + 1
            continue
        yield obj
        i = end


def to_commands(raw: str, width: int, height: int) -> list[str]:
    """Freefall command lines for every computer_use tool call in a MolmoWeb2 reply."""
    out: list[str] = []
    for call in _calls(raw):
        if not isinstance(call, dict):
            continue
        args = _args_of(call)
        if args is None:
            continue
        cmd = _one(args, width, height)
        if cmd:
            out.append(cmd)
    return out


def plain_commands(raw: str) -> list[str]:
    """Command lines a model wrote in Freefall's own format, from the final answer
    section of its reply (after the last thought block), without repeats."""
    tail = raw.split("</think>")[-1].replace("<think>", "")
    out: list[str] = []
    for line in tail.splitlines():
        line = line.strip()
        if line and line not in out:
            out.append(line)
    return out[:6]


def _context_fields(text: str) -> tuple[str, str]:
    """(task, feedback) from Freefall's user message (build_context in brain/prompt.py)."""
    task = re.search(r"^Task: (.*)$", text or "", re.M)
    feedback = re.search(r"^Feedback: (.*)$", text or "", re.M)
    return (
        task.group(1).strip() if task else "",
        feedback.group(1).strip() if feedback else "",
    )


class MolmoWebProvider(OpenAICompatibleProvider):
    """Ollama-hosted MolmoWeb2 in its native conversation format, adapted to Freefall.

    The reply is buffered until the stream ends (a MolmoWeb2 step is a short
    thought plus one tool call, and local generation is the slow part), then each
    tool call is emitted as Freefall command lines for the same frame. The raw
    replies are kept as the assistant turns of the native conversation, so later
    turns see what the model did before, as in Ai2's MolmoWeb2VLLMAgent.
    """

    def __init__(self, *args, **kwargs) -> None:
        super().__init__(*args, **kwargs)
        self._goal = ""
        self._history: list[str] = []  # raw assistant replies, one per planner turn
        self._observations: list[str] = []  # what happened after each, as short text

    def payload(self, messages: list[Message], images: Sequence[Frame], max_tokens: int) -> dict:
        context = next((m.content for m in reversed(messages) if m.role == "user"), "")
        task, feedback = _context_fields(context)
        if not self._goal:
            self._goal = task or "Do the user's task on this computer."
        img_parts = [{"type": "image_url", "image_url": {"url": f.data_url()}} for f in images]
        out: list[dict] = [{"role": "system", "content": SYSTEM_MESSAGE}]
        if not self._history:
            out.append({"role": "user", "content": img_parts + [{"type": "text", "text": "\n" + self._goal}]})
        else:
            out.append({"role": "user", "content": self._goal})
            start = max(0, len(self._history) - MAX_STEPS_IN_CONTEXT)
            for i in range(start, len(self._history)):
                out.append({"role": "assistant", "content": self._history[i]})
                if i < len(self._history) - 1:
                    out.append({"role": "user", "content": self._observations[i] or USER_MESSAGE})
            obs = self._observations[-1] or feedback
            text = (obs + "\n" if obs else "") + USER_MESSAGE
            out.append({"role": "user", "content": img_parts + [{"type": "text", "text": "\n" + text}]})
        p = {
            "model": self.model,
            "messages": out,
            "stream": True,
            "max_tokens": max(max_tokens, 1024),
            "temperature": 0.0,
            "stream_options": {"include_usage": True},
        }
        if self.think_off:
            p.update(OLLAMA_THINK_OFF)
        return p

    async def stream(
        self,
        messages: list[Message],
        *,
        images: Sequence[Frame] = (),
        tools: Sequence[ToolSpec] = (),
        max_tokens: int = 800,
    ) -> AsyncIterator[str]:
        chunks: list[str] = []
        async for text in super().stream(messages, images=images, tools=tools, max_tokens=max_tokens):
            chunks.append(text)
        raw = "".join(chunks)
        if os.environ.get("FREEFALL_MOLMOWEB_DEBUG"):
            print("molmoweb raw reply:", repr(raw[:1500]), file=sys.stderr)
        frame = images[-1] if images else None
        width = int(getattr(frame, "width", 0) or 0) or 1280
        height = int(getattr(frame, "height", 0) or 0) or 720
        lines = to_commands(raw, width, height)
        if not lines and "<tool_call>" not in raw:
            lines = plain_commands(raw)
        self._history.append(raw)
        self._observations.append("I ran: " + "; ".join(lines[:3]) + "." if lines else "")
        for line in lines:
            yield line + "\n"
