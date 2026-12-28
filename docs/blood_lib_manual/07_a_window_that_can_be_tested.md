# A Window That Can Be Tested

What a browser has for web pages, `ui_debug` has for programs of Blood's `ui` toolkit: pictures, what is on screen, clicks, keys, and a check of the layout. It works without a screen.

## Give the tools to Claude Code

```bash
cd ~/hero/code/blood_lib && make mcp      # builds, and registers `blood_ui` for all new sessions of this user
```

Then ask for it in words: *"Start ~/hero/code/blood_office/target/bloodoffice-ui with a copy of offer.docx, make the title bold, and show me."*

| Tool | What it does |
|---|---|
| `ui_start` `ui_stop` `ui_list` `ui_log` | run a program under hero_proc or in screen, and read what it wrote |
| `ui_screenshot` | a picture of the window, or of one element or part, up to 8 times as sharp |
| `ui_elements` | everything on screen as text: id, role, label, value, state, place |
| `ui_click` `ui_hover` `ui_drag` `ui_scroll` | by the label or id of an element, or by x and y |
| `ui_type` `ui_key` | text, and keys such as `ctrl+s` |
| `ui_resize` | another size |
| `ui_check` | overlaps, cut text, low contrast, targets too small or outside the window |
| `ui_wait` | until a text is there, or gone |

An action answers when the window has drawn the result. With `picture: true` it gives a picture at once. Without the name of a window, a tool takes the one used last.

## Make your program testable

Most programs change one word, `ui.run` into `ui_debug.run`:

```blood
pub fn main() -> u8 {
    provide { std.sys.Host, ui.WindowHost, std.tasks.PoolTasks } {
        if command_line.standard(command_line.About { name: "greeter", version: "0.1.0", line: "Greets who is named", serves: false, window: true }, std.os.args()) is .Some(code) { return code }
        ui_debug.run("Greeter", 360.0, 420.0, State {}, draw, on)
    }
}
```

The first line gives it the standard commands, from the library `command_line`. So it can also start itself: `greeter --start --debug test_one`, `--list`, `--stop --debug test_one`.

A program with a loop of its own makes a `Probe` and calls `probe.turn(...)` after drawing. If it paints by itself instead of with widgets, it also says what it painted, with `ui_debug.element(...)`. BloodOffice does both: `ui/debug.blood` and `ui/main.blood` in `blood_office`.

A new repo with all of this: `scripts/new_window.sh`, see *Use a Library*.

## A test without Claude

`testing/blood_ui.py` uses the same tools from Python:

```python
sys.path.insert(0, "../blood_lib/testing")
from blood_ui import Ui, pixels
with Ui() as ui:
    ui("ui_start", window="test_mine", command=[program])
    ui("ui_click", on="Greet")
    assert "Hello" in ui("ui_elements", find="hello")
    ui("ui_stop", window="test_mine")
```

`integration_test/window.py` is a whole one.

## Build it on Linux

`scripts/build_window.py PACKAGE.main target/NAME`, called in the folder of your repo, builds with the libraries in `~/.local/blood-ui`: Clang 19, wgpu-native 29, a graphics card in software, the UI libraries and fonts. It also needs the source of Blood in `~/hero/code/blood`.

**`~/.local/blood-ui` was put together by hand on one machine, and there is no installer yet.** With the libraries installed in the system, plain `blood build` should do; that was not tried. On Ubuntu they are these, and wgpu-native 29 in `/usr/local`:

```bash
sudo apt install clang-19 mesa-vulkan-drivers libwayland-dev libxkbcommon-dev libxcb1-dev \
  libharfbuzz-dev libfreetype-dev libfontconfig-dev
```

## The options of the program

| | |
|---|---|
| `--debug NAME` | the window is in memory, and can be used by tests as NAME |
| `--debug NAME --visible` | a window on the screen, which tests can use too |
| neither | nothing is different: no socket, and no way in |

## Good to know

- **Who may use it:** only programs on this Hero, with a session of hero_router. It can press any button, so do not leave it on.
- Input goes the way of the system's own, through the loop of the program. So a test meets what a person meets.
- A window on a screen cannot be read back. Its picture is drawn once more in memory, and does not show what is only under the pointer.
- `out_of_view` marks an element that is scrolled away. A click on it is refused, because it would hit something else.
- `ui_check` gives hints. Some are as they should be; look at the picture too.
- Made and tested on Linux. On macOS it was not tried.
