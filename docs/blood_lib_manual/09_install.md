# Install

**All repos at once, on a new machine:**

```bash
lab repo pull blood_code/blood_lib
~/hero/code/blood_lib/start.sh
```

This gets every repo of `blood_code`, installs what is missing, and says what you can do next. Call it again to bring everything up to date.

**`make setup` in any Blood repo looks at what the machine has, and installs what is missing.** It needs no root. Every build does the same look, in 0.01 second, so you seldom call it yourself.

| Command | What it does |
|---|---|
| `make setup` | says of each part whether it is there, and installs what is not |
| `make setup-check` | only looks. It fails when something is missing |
| `make claude` | shows how to give Claude the tools to see and use windows |

## What it installs

| Part | Where | On |
|---|---|---|
| Blood 0.0.28, or 0.0.26 for a repo that still names that | `~/.blood`, with a link in `~/.local/blood` | Linux, Mac |
| `blood_lib` | next to your repo, by `lab repo pull` | Linux, Mac |
| **Blood UI** | `~/.local/blood-ui`, 500 MB | Linux |
| `blood-ui-mcp`, the tools for Claude and for tests | `~/hero/bin` | Linux, Mac |

What only the system can install, it names with the command, such as `sudo apt-get install clang`.

All downloads are checked against a known checksum or commit. The libraries from Ubuntu are checked by `apt`.

## On a Mac

You need macOS 15 or newer on Apple Silicon, and the Command Line Tools of Xcode 16.3 or newer:

```bash
xcode-select --install
lab repo pull blood_code/blood_office
cd ~/hero/code/blood_office && make ui
```

There is no Blood UI to install: macOS has all of it. The fonts are in the program.

**No Mac is part of our tests.** An earlier version of Blood Office did run on one. We do compile its code for macOS up to the last step, linking, which needs a Mac. So if `make build` stops there, send us what it says.

## Blood UI, and its version

A program with a window has wgpu-native in itself. The other libraries it finds in the system, or in `~/.local/blood-ui`. Building one needs more than a server: Clang 19, wgpu-native 29, a graphics card in software, the UI libraries, and the source of `ui`. `scripts/install_ui.sh` puts all of it in one folder, and nothing in the system.

The file `VERSION` in that folder says what it is, for example `2 blood-0.0.28 Linux-x86_64`.

- **The right version is there:** nothing happens.
- **Another version, or none:** it is built anew, once, in about 10 seconds on a fast line.
- **It goes wrong:** the old one stays. A new one is only kept when a small program compiles and runs with it.

| Command | |
|---|---|
| `scripts/install_ui.sh check` | is it the right version? |
| `scripts/install_ui.sh again` | build it anew, whatever is there |
| `scripts/install_ui.sh extra` | also a display without a screen, a PDF reader and Asian fonts, for the tests of `blood_office` |

**You change what goes in it?** Raise `UI_VERSION` in `scripts/versions.sh`, and every machine builds the new one at its next `make`. 

**A newer Blood?** Put the values of now in `BLOOD_BEFORE`, and the new ones in `BLOOD_VERSION`, `BLOOD_COMMIT` and `BLOOD_INSTALLER`. Then the repos move one by one: each builds with the version its `workspace.blood` names, and `blood` picks that one itself. Each version has its own Blood UI: when `~/.local/blood-ui` is for the other one, it is in `~/.local/blood-ui-<version>`. Make `BLOOD_BEFORE` empty when the last repo has moved. Meanwhile the libraries here have to work with both.

It knows Ubuntu and Debian. It was tested on Ubuntu 24.04 with an Intel or AMD processor; ARM is in it, but was not tried. Older versions of Ubuntu do not have Clang 19.

## Give the tools to Claude

`make claude` shows this with the right path:

```bash
claude mcp add --scope user blood_ui -- ~/hero/bin/blood-ui-mcp
```

Then start a **new** session, and ask for example: *"Start target/greeter with blood_ui, take a screenshot, and check the layout."*
