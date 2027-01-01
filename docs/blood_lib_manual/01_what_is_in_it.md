# The Blood Libraries

**These are the parts that our apps share, so that each of them is made once.** A library is code that is no app itself: an app takes it in and uses it. All of ours are in one repo, `blood_lib`, and are written in the language Blood. An app names what it uses, and `make` brings it in.

> **Part of Hero OS.** [Hero OS](https://bloodos.twin.tf/hero-os/) is all our apps together: one place to work for people and agents, on a machine that is yours. These libraries are what its apps share.

## Why we made it

Every app has to start and stop. It has to talk with other apps, and keep its data on the disk. When each app does that in its own way, you learn it again for each one, and a fault that is solved in one is still there in all others.

Copies do not help: after a month no two are the same. So there is one place. **A piece of code goes here when a second app needs it.** Until then it stays where it is.

## What it does

| An app wants to | It takes |
|---|---|
| talk with other apps, and be called by them | `rpcbin` |
| keep its data | `store`, or `foundry_rows` for files in a repository |
| start, stop and say whether it runs, with the same words as all others | `command_line` |
| show web pages, without opening a port | `webrpc` |
| make a book or a PDF, or show one | `docgen`, `pdf_writer`, `docs_view` |
| have its window seen and used by a test or an agent | `ui_debug` |

There are 24 of them. The [whole list](#all-libraries) is at the end of this page.

## How it fits together

<!-- mdbooklet:image width="100%" align="center" caption="The apps, the libraries that they share, and the language below" -->
![Apps on top, the libraries in the middle, Blood below](svg/parts.svg)

1. **The apps are on top.** Each has only what is special for it, and names the libraries that it needs.
2. **The libraries are in the middle.** Some use each other: almost all that talks uses `rpcbin`.
3. **Blood is below**: the language, its compiler, and the library that comes with it.
4. When you build, `make` copies what you named from `blood_lib`, which lies beside your repo. What comes out is one program with all of it inside. The user of an app never installs a library.

## What makes it different

- **Always the newest.** An app does not name a version. It is built with the newest libraries of its branch, so a fault that is solved here is gone from each app at its next build. See [Which Version You Get](03_which_version.md).
- **The same bytes as in Rust.** `rpcbin` and `store` pack a message and a row as our libraries in Rust do. So an app in Blood and one in Rust can talk, and read the same file.
- **An agent can use a window.** With `ui_debug` it sees what is on the screen as text, clicks, types, and checks the layout, without a screen. See [A Window That Can Be Tested](07_a_window_that_can_be_tested.md).
- **You take only what you need.** What needs a window is a library of its own, so a service does not get all of that with it.

Always the newest has a price: a mistake here reaches every app. And you cannot ask for the libraries of last month by a number. Where that matters more, a package manager that holds each version does better.

## How far it is

- **They are in use.** More than 30 of our repos take `rpcbin` and `command_line` from here (counted on 1 January 2027).
- **They are made for our own apps.** They can change at any time, and then the apps change along.
- **Blood is young**: version 0.0.29, before its first real release.
- **Tested on Linux** with an Intel or AMD processor. They are also built for the Mac with Apple silicon at every change, but the tests do not run there. Linux on ARM was not tried. See [Install](09_install.md).

## Where to go

| You want to | Read |
|---|---|
| set up a machine | [Install](09_install.md) |
| use a library in an app, or begin a new app | [Use a Library](02_use_a_library.md) |
| know which version you get | [Which Version You Get](03_which_version.md) |
| change one, or add one | [Change or Add a Library](04_change_a_library.md) |
| know one of them better | [The Command Line](05_the_command_line.md), [RPC, the Store and the Macros](06_rpc_store_and_macros.md), [A Window That Can Be Tested](07_a_window_that_can_be_tested.md), [Pages and compression](08_pages_and_compression.md) |

## All libraries

| Library | What it does | Needs |
|---|---|---|
| `rpcbin` | binary RPC, the way Hero apps talk: packing, ids, server, client, sessions, live streams | |
| `command_line` | `--start`, `--stop`, `--list`, `--status`, `--debug` and the others, the same in every app | `rpcbin` |
| `store` | the rows of a service in SQLite, in the same file as the Rust library | `rpcbin` |
| `foundry_rows` | those rows as files in a Foundry repository, another one for each vault | `rpcbin`, `store` |
| `oschema` | reads the `.oschema` files of a service, for an app that shows or checks a contract | |
| `openrpc` | the OpenRPC document of an `.oschema`, with its intents, word for word as Rust makes it | `oschema`, `rpcbin` |
| `pdf_writer` | makes PDF files: text in embedded fonts, forms, pictures, links, an outline. Also reads TrueType and OpenType fonts | |
| `hero_link` | calls between two Heroes without a router: for a program with a key of its own, such as a builder that stands alone | `rpcbin` |
| `webrpc` | a web server without a port of its own: pages and files over binary RPC, behind hero_proxy | `rpcbin` |
| `ui_debug` | tests and agents can see and use the window of an app | `ui_debug_api`, `command_line`, `rpcbin` |
| `ui_debug_api` | the calls behind that, for both sides | `rpcbin` |
| `fonts` | 20 free fonts inside the app itself, so text looks the same everywhere | |
| `docgen` | makes books from folders of Markdown: HTML, ebook, EPUB, Markdown, Word and PDF, with all macros and drawings | `docgen_assets`, `oschema`, `pdf_writer` |
| `docgen_assets` | the fonts, style sheets and scripts of those books | |
| `docgen_live` | what macros ask of hero_reflex and hero_forge_api | `docgen`, `rpcbin` |
| `docbook` | a book as pages that an app can show, from its source or from an ebook | `docgen` |
| `docs_view` | shows such a book in a window, without a browser | `docbook`, `ui_debug` |
| `flow_types` | the types of a flow: a graph of schemas, whether a value fits, and how a type is written. Pure | |
| `cel` | expressions in CEL: read, checked against types, and computed over JSON values. Pure: it can reach no file, clock or network | `flow_types` |
| `builds` | programs in Blood that are built already, from the build master: fetched, checked, put in their place, and the one of before back when the new one does not run. `hproc update` and `hnav` use it | |
| `machine` | the machine itself, for an app that works on it: starting programs, files, archives, downloads, disks and a path policy. It knows nothing of a service: who listens gives a layer of `Report` | |
| `drive` | folders of this disk as a drive that others read and change: paths that cannot leave the folder, a version for each file, uploads in parts, locks. A service puts its domain `vfs` on it: see `server/vfs_live.blood` in `blood_voice` and `blood_code` | |
| `mac_proc` | the files of `/proc` on macOS: with its layer a program that reads them runs there unchanged. Does nothing on Linux | |
| `zstd` | the C compressor, for output that is the same to the byte as in Rust | |

The **macros** are in the library whose types they make: `rpcbin.Wire` and `rpcbin.Api` in `rpcbin`, `store.Obin` in `store`.

### What else is in the repo

| Folder | What it is |
|---|---|
| `tools/ui_mcp` | `blood-ui-mcp`: gives Claude the tools to see and use windows |
| `examples/window` | a small window to copy from |
| `testing/blood_ui.py` | the same tools for a test script in Python |
| `scripts` | how a repo gets its libraries, and how a window is built |

The generator `oschema` is not here but in `blood_oschema`: it is a program that writes code, not a library.
