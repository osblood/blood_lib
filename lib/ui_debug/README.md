# ui_debug

Tests and agents can see and use the window of a program that is started with `--debug NAME`. In most programs `ui.run` becomes `ui_debug.run`, with the same arguments.

All of it: *A Window That Can Be Tested* in `blood_lib/docs/blood_lib_manual`.

| You need | Use |
|---|---|
| a window | `ui_debug.run` |
| also the light or dark that all Blood windows share | `ui_debug.run_shaded` |
| also something to do between the drawings, such as taking answers of a task | `ui_debug.run_with` |
| also to measure text, upload pictures, add fonts, fill the clipboard or change the theme | `ui_debug.run_with_window` |

With the last one your function gets `News`: the size of the window, and the answers to what it asked before. It gives back a `Turn`, and in `Turn.wish` what it asks now. When that has an answer, the next round comes at once.
