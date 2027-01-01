# docs_view

Shows a book of `docbook` in a window of `ui`, without a browser: contents, search, pages, drawings in light and dark, bookmarks, and how far each book was read.

The state is a `Reader`. Four calls join it to a program; `blood_navigator/app/docs.blood` and `run_window` in `app/main.blood` do it in the Navigator.

| Where | Call |
|---|---|
| at the start | `Reader.new(skin)` for the list of books, `Reader.of(skin, path)` for one |
| in `draw` | `docs_view.draw(reader, mut v) { move e => YourMsg.Docs(e) }` |
| in `on` | `reader.on(event)` |
| in each turn of the window | `reader.turn(news, room)`, and return what it gives |

**The window must run with `ui_debug.run_with_window`**, because the reader has text measured and pictures uploaded.

Reading a book takes time, so it is done beside the window. After `on`, `reader.asks` holds what is wanted:

- `Shelf`, `Book` and `Keep`: send them to a task that runs `docs_view.serve(asks, answers, places)`, and give each answer to `reader.heard(answer)`.
- `Web`, `Copy` and `Dark` are for your program: open an address, fill the clipboard, change the colours.
- `Window` comes only with `reader.windows = true`: show the book at that path in a window of its own.

**Full width** lets the page take all the room, without the contents. `reader.is_wide()` says so: a program can then take away what it has around the reader.

**Only books of `blood_code` are on the shelf**, and those that came with the program. The others come when somebody presses *Show them*; until then they are also not under *Continue reading* and *Bookmarks*. `reader.only` has the names.

**Bookmarks and progress** are in one JSON file, `Places.memory`. `$PATH_VAR/docs_view/reading.json` is the one that all readers of a person share; `serve` adds each change to it. When the window closes, call `reader.keep()` and send the last `Keep` before you close the channel, so that the exact place is kept.

`room` is the part of the window that the reader has. `reader.themes = false` and `reader.shelves = false` hide the buttons for colours and for the list, for a program that has its own. `reader.lead` is the room at the left of the bar for the buttons of the window; `reader.keys = false` leaves the keys to a dialog. `Skin` holds the colours: start from `Skin.light()` or `Skin.dark()` and change them.
