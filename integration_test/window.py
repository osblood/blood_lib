#!/usr/bin/env python3
"""The example with ordinary widgets, seen and used as Claude does. `window.py [PROGRAM]`"""
import os, subprocess, sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, f"{HERE}/testing")
from blood_ui import Ui, pixels

PROGRAM = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else f"{HERE}/target/ui-debug-example"
TAG = os.path.basename(PROGRAM).replace("-", "_").lower()
SOCKETS = (os.environ.get("PATH_SOCKETS") or os.path.expanduser("~/hero/var/sockets")) + "/local"
VAR = os.environ.get("PATH_VAR") or os.path.expanduser("~/hero/var")


def widgets(ui):
    """The window is that of the last call, so it needs no name."""
    def seen(find): return ui("ui_elements", find=find)
    ui("ui_click", on="Your name")
    assert "focused" in seen("text field"), seen("text field")
    ui("ui_type", text="Ann Lee")
    assert "[off]" in seen("switch"), seen("switch")
    ui("ui_click", on="Loud")
    assert "checked" in seen("switch"), seen("switch")
    ui("ui_click", on="Greet")
    assert "HELLO ANN LEE!" in seen("hello"), seen("")
    assert "out_of_view" in seen("item 20") and "scroll first" in ui.refused("ui_click", on="Item 20")
    ui("ui_scroll", on="Item 3", dy=400)
    assert "out_of_view" not in seen("item 20"), seen("item 20")
    assert "scroll first" in ui.refused("ui_click", on="Item 10")
    ui("ui_click", on="Item 20")
    ui("ui_wait", find="Item 20 is picked", seconds=2)
    assert "no faults" in ui("ui_check"), ui("ui_check")
    # The window really drew: a picture has more than one color.
    assert len({p for r in pixels(ui.picture("ui_screenshot"))[2] for p in r}) > 20


def by_itself(ui):
    """The program starts its own window for tests: under hero_proc, and in screen."""
    name = f"test_{TAG}_own"
    def do(*args, code=0):
        r = subprocess.run([PROGRAM, *args], capture_output=True, text=True, timeout=30)
        assert r.returncode == code, (args, r)
        return r.stdout
    for more, by in (([], "hero_proc"), (["--screen"], "screen")):
        try:
            assert f"runs, in {by}" in do("--start", "--debug", name, *more)
            assert f"ui_{name}  running  {by}" in do("--list")
            ui("ui_click", window=name, on="Greet")
            assert "Hello" in ui("ui_elements", window=name, find="hello")
            do("--status", "--debug", name)
        finally:
            assert "is stopped" in do("--stop", "--debug", name)
        do("--status", "--debug", name, code=3)
        assert name not in do("--list")
        assert not os.path.exists(f"{SOCKETS}/ui_{name}")
    for end in ("", ".screenrc"): os.remove(f"{VAR}/command_line/ui_{name}.log{end}")


with Ui() as ui:
    names = [t["name"] for t in ui.ask("tools/list")["tools"]]
    assert len(names) == 15 and "ui_screenshot" in names, names
    assert "small letters" in ui.refused("ui_start", window="No/Name", command=[PROGRAM])
    assert "ended before" in ui.refused("ui_start", window=f"test_{TAG}_ends", command=["/usr/bin/false"])
    window = f"test_{TAG}"
    print(ui("ui_start", window=window, command=[PROGRAM]))
    try: widgets(ui)
    finally: ui("ui_stop", window=window)
    assert not os.path.exists(f"{SOCKETS}/ui_{window}/rpc_bin.sock")
    by_itself(ui)
print("ok: the window works, over MCP and by itself")
