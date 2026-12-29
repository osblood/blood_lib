# docs_view

Shows a book of `docbook` in a window of `ui`, without a browser: contents, search, pages, drawings in light and dark.

The state is a `Reader`. Four calls join it to a program; `blood_doc_generator/ui/main.blood` is a whole one in 130 lines.

| Where | Call |
|---|---|
| at the start | `Reader.new(skin)` for the list of books, `Reader.of(skin, path)` for one |
| in `draw` | `docs_view.draw(reader, mut v) { move e => YourMsg.Docs(e) }` |
| in `on` | `reader.on(event)` |
| in each turn of the window | `reader.turn(news, room)`, and return what it gives |

**The window must run with `ui_debug.run_with_window`**, because the reader has text measured and pictures uploaded.

Reading a book takes time, so it is done beside the window. After `on`, `reader.asks` holds what is wanted:

- `Shelf` and `Book`: send them to a task that runs `docs_view.serve(asks, answers, places)`, and give each answer to `reader.heard(answer)`.
- `Web`, `Copy` and `Dark` are for your program: open an address, fill the clipboard, change the colours.

`room` is the part of the window that the reader has. `reader.themes = false` and `reader.shelves = false` hide the buttons for colours and for the list, for a program that has its own. `Skin` holds the colours: start from `Skin.light()` or `Skin.dark()` and change them.
