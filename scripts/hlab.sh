#!/usr/bin/env bash
# Runs hlab, and brings it when this machine has none: `hlab.sh make release`. The Makefile of a repo with hlab.toml calls it, and so do the build machines.
#   HLAB=FILE               this one, and no other
#   ~/hero/bin/hlab         the one that is installed; PATH_BIN says that it is elsewhere
#   ~/.cache/hlab/BRANCH/   else the newest build of it, from the build master. Is that not to be reached, then the one of last time
# HLAB_BRANCH: main, integration or development, the last one when nothing is said.
set -euo pipefail
hlab=${HLAB:-}
[ -n "$hlab" ] || { hlab=${PATH_BIN:-$HOME/hero/bin}/hlab; [ -x "$hlab" ] || hlab=; }
if [ -z "$hlab" ]; then
    branch=${HLAB_BRANCH:-development}
    to=$HOME/.cache/hlab/$branch
    hlab=$to/hlab
    url=${HERO_BUILDS_URL:-https://builds.twin.tf}
    # First whole, then run: half a script does nothing. A line that breaks halfway is no reason to fail, so it tries four times.
    get() { local script; script=$(curl -fsSL --retry 3 --connect-timeout 10 "$url/latest/install.sh") && printf '%s\n' "$script" | sh -s -- --branch "$branch" --to "$to" hlab >&2; }
    got=; for wait in 2 5 10 0; do if get; then got=1; break; fi; sleep "$wait"; done
    if [ -n "$got" ]; then :
    elif [ -x "$hlab" ]; then echo "note: $url does not answer; going on with the hlab of last time" >&2
    else echo "there is no hlab here, and $url gives none. Build it: make install in ../blood_lab" >&2; exit 1; fi
    echo "$("$hlab" --version)" >&2
fi
exec "$hlab" "$@"
