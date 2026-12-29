# Which Version You Get

| You want | Command |
|---|---|
| the newest of the branch that lies next to you, with what is not committed there | `make build` |
| the same, without asking the Forge | `make build LIB_NEWEST=0` |
| `blood_lib` on a certain branch, and up to date | `make build LIB_BRANCH=development` |
| the same, and make the branch when the Forge does not have it | `make build LIB_BRANCH=my_idea LIB_FORCE=1` |
| exactly what this repo was pushed with | `make build LIB_REV=pinned` |
| a certain commit | `make build LIB_REV=<commit>` |

**Every build takes the newest `blood_lib` first** (`scripts/newest.sh`), at most once in 5 minutes. When somebody has open work in it, nothing is changed there and the build says how far behind it is. Without network it builds with what is here.

These go with every target. To have a repo always use one branch, write `LIB_BRANCH ?= development` above `include lib.mk` in its Makefile.

**`blood_lib` is not there?** Then `lab` clones it first, on `development`.

## What lab does with your changes

`LIB_BRANCH` switches the checkout of `blood_lib` itself, with `lab repo branch`. **All repos next to it then get that branch**, also those of somebody else who works on this machine.

- What is not committed there stays. `lab` stops when the switch would write over it.
- A branch that the Forge does not have is an error, and nothing changes. `LIB_FORCE=1` makes it on this machine.
- Before it leaves a branch, `lab` pushes what is committed there. So a branch made with `LIB_FORCE=1` gets on the Forge when you go to another one.

`LIB_REV` changes nothing in `blood_lib`. It only reads that commit, which has to be on this machine.

## lib.rev

This small file is in Git. It says with which commit of `blood_lib` the repo was tested. `make push` writes it, and refuses when `blood_lib` has changes that are not committed and pushed: else nobody could build that commit again.

An older commit of your repo builds with the libraries of then:

```bash
git checkout <old commit> && make build LIB_REV=pinned
```

`lib/.from` says what is in `lib/` now, and `make libs-check` fails when that is not what `blood_lib` has committed.
