"""MolmoWeb2 on Ollama: its computer_use tool calls (0-1000 grid) become Freefall
command lines in frame pixels, and the adapter talks to the model in its native
conversation format (system "molmoweb", goal, observation, screenshot).

The raw replies in these tests are taken from real Ollama runs of molmoweb2:9b
and molmoweb2:4b on Windows (the Start button sits at about (430, 700) in the
1280x720 frame of a 1920x1080 screen).
"""

import asyncio
import json

import httpx
import pytest

from freefall.config import Config
from freefall.providers import _http, get_provider
from freefall.providers.base import Message
from freefall.providers.molmoweb import (
    MolmoWebProvider,
    USER_MESSAGE,
    _context_fields,
    plain_commands,
    to_commands,
)
from freefall.types import Frame

W, H = 1280, 720
FRAME = Frame(b"\xff\xd8\xff\xd9", W, H, 0.5)
MSGS = [Message("system", "system prompt"), Message("user", "Task: Click the Start button\nScreenshot: 1280x720 px")]


def reply(action: str, **arguments) -> str:
    call = {"name": "computer_use", "arguments": {"action": action, **arguments}}
    return "Some thought first.\n<tool_call>\n" + json.dumps(call) + "\n</tool_call>"


# ------------------------------------------------------------------ tool calls -> commands
def test_the_real_start_button_reply_becomes_a_click_on_the_start_button():
    raw = (
        "The task is to click the Windows Start button on the taskbar. The Start button is at approximately "
        '(430, 700) in the screenshot.\n<tool_call>\n{"name": "computer_use", "arguments": '
        '{"action": "click", "coordinate": [335.9, 972.2]}}\n</tool_call>'
    )
    assert to_commands(raw, W, H) == ["click 430 700 left"]
    # The same grid point on a 1920x1080 frame lands on the same button.
    assert to_commands(raw, 1920, 1080) == ["click 645 1050 left"]


def test_the_action_names_molmoweb2_emits_all_map_to_freefall_clicks():
    assert to_commands(reply("left_click", coordinate=[500, 500]), W, H) == ["click 640 360 left"]
    assert to_commands(reply("click", coordinate=[500, 500]), W, H) == ["click 640 360 left"]
    assert to_commands(reply("left", coordinate=[500, 500]), W, H) == ["click 640 360 left"]  # 4b emitted "left"
    assert to_commands(reply("right_click", coordinate=[500, 500]), W, H) == ["click 640 360 right"]
    assert to_commands(reply("double_click", coordinate=[500, 500]), W, H) == ["double 640 360"]
    assert to_commands(reply("double click", coordinate=[500, 500]), W, H) == ["double 640 360"]
    assert to_commands(reply("triple_click", coordinate=[500, 500]), W, H) == ["click 640 360 left x3"]


def test_points_outside_the_grid_are_clamped_to_the_frame_like_ai2s_parser():
    assert to_commands(reply("left_click", coordinate=[1200, -30]), W, H) == ["click 1279 0 left"]


def test_keys_are_translated_from_playwright_names():
    assert to_commands(reply("key", keys=["Control", "l"]), W, H) == ["press ctrl+l"]
    assert to_commands(reply("key", keys="Enter"), W, H) == ["press return"]
    assert to_commands(reply("key", keys=["ArrowDown"]), W, H) == ["press down"]
    assert to_commands(reply("key", keys=["Meta", "t"]), W, H) == ["press win+t"]
    assert to_commands(reply("press", key="Escape"), W, H) == ["press escape"]


def test_a_chord_with_a_key_freefall_cannot_press_is_dropped():
    assert to_commands(reply("key", keys=["Insert"]), W, H) == []
    assert to_commands(reply("key", keys=["Control", "NotAKey"]), W, H) == []


def test_type_text_is_quoted_with_freefall_escapes():
    assert to_commands(reply("type", text='hello "world"\nnext'), W, H) == ['type "hello \\"world\\"\\nnext"']
    assert to_commands(reply("type", text="C:\\new"), W, H) == ['type "C:\\\\new"']
    assert to_commands(reply("type", text=""), W, H) == []


def test_scroll_pixels_are_positive_up_in_molmoweb_and_positive_down_in_freefall():
    assert to_commands(reply("scroll", pixels=500), W, H) == ["scroll 640 360 0 -360"]
    assert to_commands(reply("scroll", pixels=-250), W, H) == ["scroll 640 360 0 180"]
    assert to_commands(reply("scroll", pixels=0), W, H) == []


def test_wait_and_terminate():
    assert to_commands(reply("wait"), W, H) == ["wait 2000"]
    assert to_commands(reply("terminate", answer="Opened the Start menu."), W, H) == ['done "Opened the Start menu."']
    assert to_commands(reply("finish"), W, H) == ['done "task finished"']


def test_browser_only_and_unknown_actions_are_skipped():
    assert to_commands(reply("visit_url", url="https://example.com"), W, H) == []
    assert to_commands(reply("history_back"), W, H) == []
    assert to_commands(reply("teleport"), W, H) == []


def test_bare_json_and_string_arguments_are_read():
    raw = '{"name":"computer_use","arguments":"{\\"action\\":\\"double click\\",\\"point\\":{\\"x\\":250,\\"y\\":750}}"}'
    assert to_commands(raw, W, H) == ["double 320 540"]
    assert to_commands("just prose, no call", W, H) == []


def test_plain_command_lines_after_the_last_thought_are_taken_once():
    raw = (
        "The task: click the File Explorer folder icon.\n</think>\n\nclick 555 700\nwait 1000\n"
        'click 555 700\nsay "File Explorer clicked"'
    )
    assert plain_commands(raw) == ["click 555 700", "wait 1000", 'say "File Explorer clicked"']
    assert plain_commands("just prose, no commands") == ["just prose, no commands"]


# ------------------------------------------------------------------ provider selection & payload
def test_create_picks_the_adapter_only_for_ollama_molmoweb_models():
    cfg = Config()
    assert isinstance(get_provider("ollama:molmoweb2:9b", cfg), MolmoWebProvider)
    assert isinstance(get_provider("ollama:molmoweb2:4b", cfg), MolmoWebProvider)
    assert not isinstance(get_provider("ollama:qwen3.5:4b", cfg), MolmoWebProvider)
    assert not isinstance(get_provider("lmstudio:molmoweb2:9b", cfg), MolmoWebProvider)


def test_context_fields_read_task_and_feedback():
    ctx = (
        "Task: Click the Start button\nScreenshot: 1280x720 px of display 1 (1920x1080 px), captured at t=0.10s\n"
        "Held modifiers: none\nConfirmed commands: none\nFeedback: click posted"
    )
    assert _context_fields(ctx) == ("Click the Start button", "click posted")
    assert _context_fields("no fields here") == ("", "")


def test_payload_is_molmowebs_native_conversation():
    p = MolmoWebProvider("molmoweb2:9b", None, "http://localhost:11434/v1", vendor="ollama", think_off=True)
    body = p.payload(
        [Message("system", "You are Freefall ... reply with command lines"), Message("user", "Task: Open Notepad\nScreenshot: 1280x720 px")],
        [FRAME],
        600,
    )
    assert body["model"] == "molmoweb2:9b" and body["stream"] is True
    assert body["messages"][0] == {"role": "system", "content": "molmoweb"}
    parts = body["messages"][1]["content"]
    assert body["messages"][1]["role"] == "user"
    assert parts[0]["type"] == "image_url" and parts[0]["image_url"]["url"].startswith("data:image/jpeg;base64,")
    assert parts[1] == {"type": "text", "text": "\nOpen Notepad"}
    assert body["temperature"] == 0.0 and body["max_tokens"] >= 1024
    assert body["think"] is False and body["reasoning_effort"] == "none"  # Ollama thinking off


def test_second_turn_carries_goal_history_and_observation():
    p = MolmoWebProvider("molmoweb2:9b", None, "http://localhost:11434/v1", vendor="ollama", think_off=True)
    p._history.append("<tool_call>raw first reply</tool_call>")
    p._observations.append("I ran: click 10 20 left.")
    body = p.payload(MSGS, [FRAME], 600)
    assert [m["role"] for m in body["messages"]] == ["system", "user", "assistant", "user"]
    assert body["messages"][1]["content"] == "Click the Start button"
    assert body["messages"][2]["content"] == "<tool_call>raw first reply</tool_call>"
    last = body["messages"][3]["content"]
    assert last[0]["type"] == "image_url"
    assert "I ran: click 10 20 left." in last[1]["text"] and USER_MESSAGE in last[1]["text"]


# ------------------------------------------------------------------ the stream
def sse(events):
    body = "".join(f"data: {json.dumps(e)}\n\n" for e in events) + "data: [DONE]\n\n"
    return httpx.Response(200, content=body.encode(), headers={"content-type": "text/event-stream"})


@pytest.fixture
def mock(monkeypatch):
    seen = []

    def install(handler):
        def wrapped(request):
            seen.append(request)
            return handler(request)

        c = httpx.AsyncClient(transport=httpx.MockTransport(wrapped))
        monkeypatch.setattr(_http, "client", lambda base_url="": c)
        return seen

    return install


def collect(provider, messages=MSGS, images=(FRAME,)):
    async def go():
        return [c async for c in provider.stream(messages, images=images, max_tokens=50)]

    return asyncio.run(go())


def test_stream_translates_a_reply_and_remembers_it_for_the_next_turn(mock):
    seen = mock(
        lambda r: sse(
            [
                {"choices": [{"delta": {"content": "The task is to click Start.\n<tool_call>\n"}}]},
                {
                    "choices": [
                        {
                            "delta": {
                                "content": '{"name": "computer_use", "arguments": {"action": "click", '
                                '"coordinate": [335.9, 972.2]}}\n</tool_call>'
                            }
                        }
                    ]
                },
                {"choices": [], "usage": {"prompt_tokens": 100, "completion_tokens": 20}},
            ]
        )
    )
    p = MolmoWebProvider("molmoweb2:9b", None, "http://localhost:11434/v1", vendor="ollama", think_off=True)
    out = "".join(collect(p))
    assert out == "click 430 700 left\n"
    assert len(p._history) == 1 and "<tool_call>" in p._history[0]
    assert p._observations == ["I ran: click 430 700 left."]
    sent = json.loads(seen[0].content)
    assert sent["messages"][0]["content"] == "molmoweb"
    assert p.timing.input_tokens == 100 and p.timing.output_tokens == 20


def test_stream_without_a_tool_call_passes_plain_command_lines_through(mock):
    mock(
        lambda r: sse(
            [
                {
                    "choices": [
                        {
                            "delta": {
                                "content": "The task: click the File Explorer folder icon.\n</think>\n\n"
                                "click 555 700\nwait 1000\nclick 555 700\n"
                            }
                        }
                    ]
                }
            ]
        )
    )
    p = MolmoWebProvider("molmoweb2:9b", None, "http://localhost:11434/v1", vendor="ollama", think_off=True)
    assert collect(p) == ["click 555 700\n", "wait 1000\n"]
