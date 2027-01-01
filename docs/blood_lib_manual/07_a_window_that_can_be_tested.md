# A Window That Can Be Tested

What a browser has for web pages, `ui_debug` has for apps of Blood's `ui` toolkit: pictures, what is on screen, clicks, keys, and a check of the layout. It works without a screen.

## Give the tools to Claude Code

```bash
cd ~/hero/code/blood_lib && make mcp      # builds, and registers `blood_ui` for all new sessions of this user
```

Then ask for it in words: *"Start ~/hero/code/blood_office/target/hoffice with a copy of offer.docx, make the title bold, and show me."*

| Tool | What it does |
|---|---|
| `ui_start` `ui_stop` `ui_list` `ui_log` | run an app under hero_proc or in screen, and read what it wrote |
| `ui_screenshot` | a picture of the window, or of one element or part, up to 8 times as sharp |
| `ui_elements` | everything on screen as text: id, role, label, value, state, place |
| `ui_click` `ui_hover` `ui_drag` `ui_scroll` | by the label or id of an element, or by x and y |
| `ui_type` `ui_key` | text, and keys such as `ctrl+s` |
| `ui_resize` | another size |
| `ui_check` | overlaps, cut text, low contrast, targets too small or outside the window |
| `ui_wait` | until a text is there, or gone |

An action answers when the window has drawn the result. With `picture: true` it gives a picture at once. Without the name of a window, a tool takes the one used last.

## Make your app testable

Most apps change one word, `ui.run` into `ui_debug.run`:

```blood
pub fn main() -> u8 {
    provide { std.os.Libc, std.sys.Host, ui.WindowHost, std.tasks.PoolTasks } {
        if command_line.standard(command_line.About { name: "greeter", version: "0.1.0", line: "Greets who is named", serves: false, window: true }, std.os.args()) is .Some(code) { return code }
        ui_debug.run("Greeter", 360.0, 420.0, State {}, draw, on)
    }
}
```

The first line gives it the standard commands, from the library `command_line`. So it can also start itself: `greeter --start --debug test_one`, `--list`, `--stop --debug test_one`.

**A window that calls a server** should never wait for it. `ui_debug.run_with` is the same loop with a `turn` in it: other tasks make the calls, and `turn` takes in what they found and says whether to draw again. It can also hand back input for after the drawing, such as a wheel far down to show the newest message. Call `rpcbin.stop_signals()` before the first `fork`, and give the result to it. Example: `mail/main.blood` and `link/calls.blood` in `blood_communicator`.

An app with a loop of its own makes a `Probe` and calls `probe.turn(...)` after drawing. If it paints by itself instead of with widgets, it also says what it painted, with `ui_debug.element(...)`. BloodOffice does both: `ui/debug.blood` and `ui/main.blood` in `blood_office`.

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

`integration_test/window.py` is a whole one. With `Ui(["sudo", "-n", "env", "HOME=/root"])` it drives the windows of another account.

## Build it

`scripts/build_window.py PACKAGE.main target/NAME`, called in the folder of your repo. On a Mac that is plain `blood build`. On Linux it uses the libraries that `make setup` installs, because Blood refuses headers that lie outside its own packages.

Packages that a `package.blood` takes with `source: .Git` work too, such as BloodHeroUI (`hero`): they are cloned once into `target/window-VERSION/git`, at the tag, and must have the commit that `package.lock` names. Two builds in one repo at the same time do not work: they share that folder.

### One app that is also a server

Linux wants all libraries of an app before it starts. So an app with a window does not even answer `--version` on a server that has no window libraries. Build it with `--late` when it has work to do there:

```bash
build_window.py --late PACKAGE.main target/NAME
```

Such an app starts everywhere, and opens those libraries when it first draws. If one is missing then, it says which, and what to install. `blood_videoconf` is built this way: `hmeet --server` needs none of them. It works for Linux on Intel and AMD; on a Mac there is nothing to do.

## Light and dark

All Blood windows share one setting, `~/.config/hero-blood/theme.env`. An app takes part with `ui_debug.run_shaded`, in the place of `ui_debug.run`. It asks for two short functions: how the window is now, and how to make it light or dark.

```blood
let shade = command_line.Shade.of(std.os.args())
let model = Model { dark: shade.dark }
ui_debug.run_shaded("Greeter", 900.0, 600.0, move shade, move model, draw, on,
    { s => s.dark }, { mut s, dark => s.dark = dark })
```

The switch in your window only changes the model. `run_shaded` sees that and writes the file, and it brings in what another window chose. An app with a loop of its own calls `shade.turn(s.dark)` once in each round, and takes over the value that comes back, if any.

- Do not keep light or dark in a file of your own, and do not ask the system for it.
- `--light` and `--dark` are read by `Shade.of`: they are for that window only.
- A window with `--debug` follows the setting, but does not write it. A test that wants to see it written names a file of its own in `HERO_THEME_ENV`.
- `testing/shade_test.py` opens the windows of all repos and looks whether they follow each other.

## The options of the app

| | |
|---|---|
| `--debug NAME` | the window is in memory, and can be used by tests as NAME |
| `--debug NAME --visible` | a window on the screen, which tests can use too |
| neither | nothing is different: no socket, and no way in |

## Good to know

- **Who may use it:** only apps on this Hero, with a session of hero_router. It can press any button, so do not leave it on.
- Input goes the way of the system's own, through the loop of the app. So a test meets what a person meets.
- A window on a screen cannot be read back. Its picture is drawn once more in memory, and does not show what is only under the pointer.
- `out_of_view` marks an element that is scrolled away. A click on it is refused, because it would hit something else.
- `ui_check` gives hints. Some are as they should be; look at the picture too.
- Made and tested on Linux. On macOS these tools were not tried yet.
