# blood_lib

The libraries that Blood programs share. One place, and no copies in other repos.

| In `lib/` | |
|---|---|
| `rpcbin` | binary RPC: packing, server, client, sessions, live streams |
| `command_line` | `--start`, `--stop`, `--list`, `--debug` and the others |
| `store` | rows in SQLite, in the form of the Rust library; and as a folder of OTOML files (`export`, `seed`, `apply`, `plan`), the same text as from Rust |
| `foundry_rows` | those rows as files in a Foundry repository, another one for each vault |
| `oschema` | reads the `.oschema` files of a service |
| `openrpc` | the OpenRPC document of an `.oschema`, with its intents, word for word as Rust makes it |
| `pdf_writer` | makes PDF files, and reads the fonts for that |
| `webrpc` | web pages over binary RPC |
| `ui_debug`, `ui_debug_api` | see and use a window from a test or an agent |
| `fonts` | 20 free fonts, inside the program |
| `cel`, `flow_types` | expressions in CEL, as in hero_reflex: read, checked and computed over JSON, without a file, a clock or a network; and the types of a flow |
| `builds` | programs in Blood from the build master: fetch, check, put in place, and back when they do not run |
| `machine` | the machine itself: programs, files, archives, downloads, disks and a path policy, for a program that works on it |
| `drive` | folders of this disk as a drive: read, change, uploads in parts, locks. For the domain `vfs` of a service |
| `mac_proc` | the files of /proc on macOS, for programs that read them |
| `zstd` | the C compressor, the same bytes as Rust |

## A new machine

```bash
lab repo pull blood_code/blood_lib
~/hero/code/blood_lib/start.sh        # gets all Blood repos, and installs what is missing
```

Call it again to bring everything up to date. What you have not committed stays as it is.

`make setup`, here or in any Blood repo, looks what is there and installs the rest, without root. More: [Install](docs/blood_lib_manual/09_install.md).

## Use it

Write `hlab.toml`, copy `scripts/thin.mk` to your repo as `Makefile`, and name the libraries in `workspace.blood` as `lib/<name>`. `make` then takes the newest of the branch from `../blood_lib`, which `lab` clones when it is not there.

```bash
make build                             # with blood_lib as it lies there
make build LIB_BRANCH=development      # lab puts it on that branch first
scripts/new_window.sh FOLDER NAME      # a new program with a window
```

## The manual

[What is in it](docs/blood_lib_manual/01_what_is_in_it.md) · [use a library](docs/blood_lib_manual/02_use_a_library.md) · [which version](docs/blood_lib_manual/03_which_version.md) · [change or add one](docs/blood_lib_manual/04_change_a_library.md) · [the command line](docs/blood_lib_manual/05_the_command_line.md) · [RPC, store, macros](docs/blood_lib_manual/06_rpc_store_and_macros.md) · [windows](docs/blood_lib_manual/07_a_window_that_can_be_tested.md) · [pages, fonts, zstd](docs/blood_lib_manual/08_pages_and_compression.md) · [install](docs/blood_lib_manual/09_install.md)

`make help` shows the rest. Our apps are made with these libraries. They can change at any time. Blood itself is at 0.0.29, before its first real release.
