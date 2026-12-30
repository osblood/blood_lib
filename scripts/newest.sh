#!/usr/bin/env bash
# Brings the checkout FOLDER up to date before a build, so that nobody builds with an old library.
#   newest.sh FOLDER
# Only a plain step forward on the branch it is on, and only when nothing is open there. Else it says that
# there is something newer, and changes nothing. No network, or no Forge: the build goes on with what is here.
# The Forge wants a login: hlab gives it to git, when it is there.
# It asks the Forge once in 5 minutes. LIB_NEWEST=0 leaves it out; LIB_NEWEST=1 asks now.
set -uo pipefail
d=$1
[ "${LIB_NEWEST:-}" != 0 ] && [ -e "$d/.git" ] || exit 0
g() { git -C "$d" "$@"; }
up=$(g rev-parse --abbrev-ref '@{upstream}' 2>/dev/null) || exit 0
seen=$(g rev-parse --absolute-git-dir)/hero_newest
if [ "${LIB_NEWEST:-}" = 1 ] || [ -z "$(find "$seen" -mmin -5 2>/dev/null)" ]; then
    touch "$seen"
    hlab=${PATH_BIN:-$HOME/hero/bin}/hlab login=()
    [ ! -x "$hlab" ] || login=(-c "credential.helper=!'$hlab' git-credential")
    GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh} -o ConnectTimeout=5 -o BatchMode=yes" \
        git -C "$d" ${login[@]+"${login[@]}"} -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=5 fetch -q 2>/dev/null \
        || echo "note: cannot ask whether $(basename "$d") has something newer; building with what is here" >&2
fi
n=$(g rev-list --count "HEAD..$up" 2>/dev/null || echo 0)
[ "$n" != 0 ] || exit 0
if [ -z "$(g status --porcelain)" ] && g merge -q --ff-only "$up" > /dev/null 2>&1; then
    echo "$(basename "$d"): $n newer commits taken, now $(g rev-parse --short HEAD)"
else
    echo "WARNING: $(basename "$d") is $n commits behind $up, and has work of its own: bring it up to date with lab repo pull" >&2
fi
