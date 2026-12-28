# Change or Add a Library

## Change one

1. Change it in `blood_lib/lib/<name>`, never in the `lib/` of your repo.
2. `make test` in your own repo uses it at once: nothing has to be committed first.
3. In `blood_lib`: `make check`, and `make test-integration` for what it does with real programs (about a minute).
4. Push `blood_lib` first, then your repo: `make push M="why"` in both.

**Every Blood repo on this machine gets your change at its next `make`**, also before you commit. For something that can break others, work on a branch, and tell who works in the other repos.

| Library | Also test |
|---|---|
| `rpcbin`, `store` | `make test-compat test-integration` in `blood_planner`, and `make test-compat` in `blood_oschema`: the same bytes as Rust |
| `zstd` | `make test-compat` in `blood_foundry`. Never take a newer libzstd by itself: the output must be that of `hero_foundry` |
| `webrpc` | `make test-integration` in `blood_publisher`. `hero_proxy` has a copy of its contract: change both |
| `ui_debug` | `make test-window` in `blood_office` |

## Add one

A piece of code goes here when a **second** repo needs it. Until then it stays where it is.

1. Make `lib/<name>/package.blood`. The folder, the package and the namespace have the same name.
2. For what it needs from here: `source: .Path { path: "../rpcbin" }`. All libraries lie side by side, here and in every `lib/`.
3. Put its tests beside it, as `<file>_tests.blood`.
4. Put a `README.md` in it of a few lines, and a line in the table of the first page.

`workspace.blood` finds it by itself.

## Rules

- **A library names no program that uses it.**
- **No `main` in a library.** A tool goes in `tools/`, an example in `examples/`.
- **What needs `ui` is a library of its own**, so that a service does not get the whole toolkit with it.
- Generated code, `gen/`, is in Git here, so a repo that uses a library does not need the generator. After a change of a schema: `make gen`, and `make gen-check` says whether that was forgotten.
- `blood` says "source was superseded by a newer owner"? We saw it once, with three builds and the linter at the same time in one checkout. Two builds at once went well each time. Run it again.
