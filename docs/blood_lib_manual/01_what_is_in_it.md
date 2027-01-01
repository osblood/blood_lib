# The Blood Libraries

**Everything that more than one Blood app needs is in one repo, `blood_lib`.** An app names what it uses, and `make` brings it in.

> **Part of Hero OS.** [Hero OS](https://bloodos.twin.tf/hero-os/) is all our apps together: one place to work for people and agents, on a machine that is yours. These libraries are what its apps share.

| Library | What it does | Needs |
|---|---|---|
| `rpcbin` | binary RPC, the way Hero apps talk: packing, ids, server, client, sessions, live streams | |
| `command_line` | `--start`, `--stop`, `--list`, `--status`, `--debug` and the others, the same in every app | `rpcbin` |
| `store` | the rows of a service in SQLite, in the same file as the Rust library | `rpcbin` |
| `foundry_rows` | those rows as files in a Foundry repository, another one for each vault | `rpcbin`, `store` |
| `oschema` | reads the `.oschema` files of a service, for an app that shows or checks a contract | |
| `pdf_writer` | makes PDF files: text in embedded fonts, forms, pictures, links, an outline. Also reads TrueType and OpenType fonts | |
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

## What else is in the repo

| Folder | What it is |
|---|---|
| `tools/ui_mcp` | `blood-ui-mcp`: gives Claude the tools to see and use windows |
| `examples/window` | a small window to copy from |
| `testing/blood_ui.py` | the same tools for a test script in Python |
| `scripts` | how a repo gets its libraries, and how a window is built |

The generator `oschema` is not here but in `blood_oschema`: it is a program that writes code, not a library.

## State

This is research; no Hero runs on it. Blood is at 0.0.29, before its first real release. The tests run on Linux; for a Mac, see *Install*.
