#!/usr/bin/env bash
# Puts blood_lib on a branch, with lab, and brings it up to date.
#   branch.sh NAME       fails when the Forge does not have it
#   branch.sh NAME 1     makes it then, from what is there now
# Changes that are not committed stay as they are; lab stops when the switch would write over them.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
out=$(lab repo branch "$1" "$here" --no-commit ${2:+--force} 2>&1) || { echo "$out" >&2; exit 1; }
now=$(git -C "$here" branch --show-current)
[ "$now" = "$1" ] || { printf '%s\nblood_lib is on %s: the Forge has no branch %s. LIB_FORCE=1 makes it\n' "$out" "$now" "$1" >&2; exit 1; }
echo "blood_lib is on $now, $(git -C "$here" rev-parse --short HEAD)"
