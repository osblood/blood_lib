# Which Version You Get

| You want | Command |
|---|---|
| the newest of the branch that lies next to you, with what is not committed there | `make build` |
| the same, without asking the Forge | `make build LIB_NEWEST=0` |
| `blood_lib` on a certain branch, and up to date | `make build LIB_BRANCH=development` |
| the same, and make the branch when the Forge does not have it | `make build LIB_BRANCH=my_idea LIB_FORCE=1` |

**Nothing is pinned.** A repo does not name a commit of `blood_lib`, and there is no way to ask for an old one.

**The branch is the level of quality.** A repo on `development`, `integration` or `main` is built with the newest `blood_lib` of that same branch. When the checkout of `blood_lib` is on another branch, the libraries come out of its Git and the checkout stays as it is. A repo on any other branch gets what lies there.

**Every build takes the newest `blood_lib` first** (`scripts/newest.sh`), at most once in 5 minutes. When somebody has open work in it, nothing is changed there and the build says how far behind it is. Without network it builds with what is here, and says so. The Forge wants a login: `hlab` gives it to Git.

These go with every target. To have a repo always use one branch, write `LIB_BRANCH ?= development` above `include lib.mk` in its Makefile.

**`blood_lib` is not there?** Then `lab` clones it first, on `development`.

## What lab does with your changes

`LIB_BRANCH` switches the checkout of `blood_lib` itself, with `lab repo branch`. **All repos next to it then get that branch**, also those of somebody else who works on this machine.

- What is not committed there stays. `lab` stops when the switch would write over it.
- A branch that the Forge does not have is an error, and nothing changes. `LIB_FORCE=1` makes it on this machine.
- Before it leaves a branch, `lab` pushes what is committed there. So a branch made with `LIB_FORCE=1` gets on the Forge when you go to another one.

## What was used

`lib/.from` says which commit and branch is in `lib/` now, and `make libs-check` fails when that is not what `blood_lib` has committed. `make push` first runs `make libs-pushed`: it refuses when `blood_lib` has changes that are not committed and pushed, because the build farm would not have them.
