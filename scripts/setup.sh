#!/usr/bin/env bash
# Looks whether this machine has what a Blood repo needs, and installs what is missing. Linux and macOS.
#   setup.sh REPO           says of each part whether it is there, and installs it when not
#   setup.sh REPO check     only says it; fails when something is missing
#   setup.sh REPO quiet     the same as without, but silent when all is well. Every build does this
#   setup.sh REPO claude    how to give Claude Code the tools to see and use windows
# It needs no root. What only the system can install, it names, with the command.
set -euo pipefail
from=$(cd "$(dirname "$0")/.." && pwd) repo=$(cd "$1" && pwd) how=${2:-install}
. "$from/scripts/versions.sh"
os=$(uname -s) bad=
want=$(sed -n 's/.*toolchain: *"\([^"]*\)".*/\1/p' "$repo/workspace.blood")
newest=$BLOOD_VERSION known=1; blood_for "$want" || known=
ui=$(ui_home); export BLOOD_FOR=$BLOOD_VERSION BLOOD_UI_HOME=$ui
bin=${PATH_BIN:-$HOME/hero/bin}
blood=${BLOOD_LINK:-$HOME/.local/blood}
has() { command -v "$1" > /dev/null 2>&1; }
good() { [ "$how" = quiet ] || printf '  ok        %-16s %s\n' "$1" "$2"; }
lacks() { printf '  MISSING   %-16s %s\n' "$1" "$2" >&2; bad=1; }
note() { [ "$how" = quiet ] || printf '  optional  %-16s %s\n' "$1" "$2"; }
does() { printf '  install   %-16s %s\n' "$1" "$2"; }
windows() { grep -qE '"lib/(ui_debug|\*)"' "$repo/workspace.blood"; }
system() { if [ "$os" = Darwin ]; then echo "xcode-select --install"; else echo "sudo apt-get install $1"; fi; }

how_to_claude() {
    cat <<T
Give the tools to Claude Code, once for all your projects:

    claude mcp add --scope user blood_ui -- $bin/blood-ui-mcp

Then start a NEW session of Claude, and ask for example:

    Start $repo/target/<program> with blood_ui, take a screenshot, and check the layout.

Is it there?   claude mcp get blood_ui
Take it away:  claude mcp remove --scope user blood_ui
T
}

# In a repo `blood` runs the version that its workspace.blood names, whichever the link points to.
blood_version() { (cd "$repo" && "$blood/blood" --version) 2>/dev/null | awk 'NR == 1 {print $2}'; }
install_blood() {
    local root=${BLOOD_HOME:-$HOME/.blood} script
    script=${XDG_CACHE_HOME:-$HOME/.cache}/blood-install-$BLOOD_VERSION.sh
    mkdir -p "$(dirname "$script")" "$(dirname "$blood")"
    curl -fsSL -o "$script" "https://raw.githubusercontent.com/anomalyco/blood/v$BLOOD_VERSION/tools/install/install.sh"
    [ "$( (sha256sum "$script" 2>/dev/null || shasum -a 256 "$script") | cut -d' ' -f1)" = "$BLOOD_INSTALLER" ] || { echo "the installer of Blood is not the one we know" >&2; rm -f "$script"; return 1; }
    sh "$script" --version "$BLOOD_VERSION" --root "$root" > "$script.log" 2>&1 || { tail -5 "$script.log" >&2; return 1; }
    # The link goes to the newest: an older one that comes beside it does not take it back.
    if [ -x "$blood/blood" ] && [ "$BLOOD_VERSION" != "$newest" ] && [ "$(blood_version)" = "$BLOOD_VERSION" ]; then return 0; fi
    # An older one that is not a link is kept beside it.
    if [ -L "$blood" ]; then rm "$blood"; elif [ -e "$blood" ]; then mv "$blood" "$blood-$(blood_version)-$(date +%s)"; fi
    ln -s "$root/toolchains/v$BLOOD_VERSION" "$blood"
}

[ "$how" != claude ] || { how_to_claude; exit 0; }
case $how in install|check|quiet) ;; *) sed -n '2,8p' "$0" >&2; exit 2 ;; esac
[ "$how" = quiet ] || echo "What $(basename "$repo") needs on this machine ($os $(uname -m)):"

if [ -z "$want" ]; then lacks toolchain "add this to workspace.blood: toolchain: \"$BLOOD_VERSION\""
elif [ -z "$known" ]; then lacks versions "this repo is for Blood $want and blood_lib is for $BLOOD_VERSION: bring both up to date"; fi
for t in git curl python3; do if has $t; then good $t "$(command -v $t)"; else lacks $t "$(system $t)"; fi; done
if has lab; then good lab "$(command -v lab)"; else note lab "gets and pushes repos; see the skill lab"; fi

if [ "$os" = Darwin ]; then
    # `ui` needs those of Xcode 16.3, which have Apple Clang 17.
    v=$( (xcode-select -p > /dev/null 2>&1 && xcrun clang --version 2>/dev/null) | sed -n 's/^Apple clang version \([0-9]*\).*/\1/p') || true
    if [ "${v:-0}" -ge 17 ]; then good "Command Line Tools" "Apple Clang $v"
    else lacks "Command Line Tools" "16.3 or newer: xcode-select --install, or Software Update when they are older"; fi
    [ "$(sw_vers -productVersion | cut -d. -f1)" -ge 15 ] || lacks macOS "15 or newer"
    [ "$(uname -m)" = arm64 ] || lacks "Apple Silicon" "Blood has no release for a Mac with an Intel processor"
fi

if [ "$(blood_version)" = "$BLOOD_VERSION" ]; then good Blood "$BLOOD_VERSION in $blood"
elif [ "$how" = check ]; then lacks Blood "$BLOOD_VERSION; there is: $(blood_version || true)"
else does Blood "$BLOOD_VERSION in $blood"; install_blood && good Blood "$BLOOD_VERSION" || lacks Blood "could not be installed"; fi

if [ "$os" = Linux ]; then
    if windows; then
        if "$from/scripts/install_ui.sh" check > /dev/null 2>&1; then good "Blood UI" "version $UI_VERSION in $ui"
        elif [ "$how" = check ]; then lacks "Blood UI" "$("$from/scripts/install_ui.sh" check 2>&1 || true)"
        else "$from/scripts/install_ui.sh" && good "Blood UI" "version $UI_VERSION in $ui" || lacks "Blood UI" "could not be installed"; fi
    fi
    if has clang || [ -x "$ui/bin/ui-clang" ]; then
        if ! has clang && [ -x "$ui/bin/ui-clang" ]; then export BLOOD_CC="$ui/bin/ui-clang"; fi
        good clang "$(command -v clang || echo "$ui/bin/ui-clang")"
    else lacks clang "$(system clang)"; fi
    if has gcc || has cc || [ -e /usr/include/stdio.h ]; then good "C library" "/usr/include"; else lacks "C library" "$(system "libc6-dev gcc")"; fi
fi

if windows && [ "$how" != quiet ]; then
    if [ -x "$bin/blood-ui-mcp" ]; then good blood-ui-mcp "$bin/blood-ui-mcp"
    elif [ "$how" = check ]; then lacks blood-ui-mcp "the tools for Claude and for the tests: make setup"
    elif [ -z "$bad" ]; then
        does blood-ui-mcp "the tools for Claude and for the tests"
        make --no-print-directory -C "$from" install-mcp && good blood-ui-mcp "$bin/blood-ui-mcp" || lacks blood-ui-mcp "could not be built"
    fi
    has claude && ! claude mcp get blood_ui > /dev/null 2>&1 && note Claude "does not have these tools yet: make claude says how"
    has hero_proc || [ -x "$bin/hero_proc" ] || note hero_proc "without it, --start uses screen"
    [ -S "${PATH_SOCKETS:-$HOME/hero/var/sockets}/local/hero_router/rpc.sock" ] || note hero_router "needed for agents and tests (--debug, --server), not for a window that you use yourself"
fi
[ -z "$bad" ] || { echo "Not everything is there: see MISSING above." >&2; exit 1; }
[ "$how" = quiet ] || echo "All is there."
