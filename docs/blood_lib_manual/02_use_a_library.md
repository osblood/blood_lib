# Use a Library

A new machine first needs `make setup`: see *Install*.

## A new app

With a window, one command makes a repo that builds and can be tested at once:

```bash
~/hero/code/blood_lib/scripts/new_window.sh ~/hero/code/my_app greeter
cd ~/hero/code/my_app && make
target/greeter --start --debug test_one
```

For a service, the skill `blood_service` has a template that does the same.

## A repo that is there already

1. Write [`hlab.toml`](#the-makefile), and copy `blood_lib/scripts/thin.mk` to the root of the repo as `Makefile`.
2. Name the libraries in `workspace.blood`, **also those that they need themselves** (last column of [the list](01_what_is_in_it.md#all-libraries)):

   ```blood
   Workspace {
       toolchain: "0.0.29"
       members: ["server", "lib/rpcbin", "lib/command_line"]
   }
   ```
3. Name them in `package.blood` of the package that uses them. The path is relative to that package:

   ```blood
   Dep { name: "command_line", source: .Path { path: "../lib/command_line" } }
   ```
4. Add `/lib/` to `.gitignore`.
5. `make build`.

### The Makefile

`hlab.toml` names the programs, and hlab does the rest: it brings the libraries before every step that needs them.

```toml
[[program]]
name = "my_app"
dir = "server"
```

A repo that must be built without hlab has a Makefile of its own, with `scripts/lib.mk`: `include lib.mk`, and `libs` before every target that calls `blood`. `blood_lab` does so, as it is hlab itself.

Never use `blood` directly in a fresh clone: `lib/` is empty until `make libs`.

`zstd` has C code. Its line needs `allow_ffi: true` too.

## Why lib/ is a mirror

`blood_lib` stands next to your repo, and the Makefile finds it there by its relative path. **Blood itself does not take that path**: a package has to lie inside the repo. We tried three ways, and it refuses all:

| Tried | Blood says |
|---|---|
| `../blood_lib/lib/rpcbin` in `members` | "is not inside the checkout" |
| the same path in a `Dep` | "does not resolve to a workspace member" |
| a link, `lib -> ../blood_lib/lib` | "is a symbolic link" |

So `make libs` mirrors what you name into `lib/`. It takes 0.1 second, and only touches what changed. The mirror is not in Git, and it is read-only, so nobody changes a copy by accident. When Blood takes paths outside a repo, only hlab and `lib.mk` have to change.
