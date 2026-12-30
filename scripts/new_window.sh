#!/usr/bin/env bash
# A new repo with a small program that has a window, which works at once and can be tested.
#   new_window.sh FOLDER NAME       NAME is its Blood package and its name on the command line
# Files that are there already are kept.
set -euo pipefail
[ $# -eq 2 ] || { sed -n '2,4p' "$0" >&2; exit 2; }
[[ $2 =~ ^[a-z][a-z0-9_]*$ ]] || { echo "a name has small letters, digits and _" >&2; exit 2; }
from=$(cd "$(dirname "$0")/.." && pwd) name=$2
mkdir -p "$1"; to=$(cd "$1" && pwd)
put() { if [ -e "$to/$1" ]; then echo "kept $to/$1"; cat > /dev/null; else mkdir -p "$(dirname "$to/$1")"; cat > "$to/$1"; fi; }
sed -e "s/ui_debug_example/$name/" -e "s/NAME: str = \"greeter\"/NAME: str = \"$name\"/" "$from/examples/window/main.blood" | put "$name/main.blood"
sed -e "s/ui_debug_example/$name/" -e 's|"../../lib/|"../lib/|' -e "s|^/// .*|/// \`$name\`: a window that agents can test.|" "$from/examples/window/package.blood" | put "$name/package.blood"
printf 'Workspace {\n    toolchain: "%s"\n    members: ["%s", "lib/rpcbin", "lib/command_line", "lib/ui_debug_api", "lib/ui_debug"]\n}\n' \
    "$(sed -n 's/.*toolchain: "\(.*\)".*/\1/p' "$from/workspace.blood")" "$name" | put workspace.blood
printf 'target/\n.blood/\n# A mirror of blood_lib, made by `make`\n/lib/\n' | put .gitignore
put lib.mk < "$from/scripts/lib.mk"
put Makefile <<M
.DEFAULT_GOAL := build
export PATH := \$(HOME)/.local/blood:\$(PATH)
include lib.mk

.PHONY: build check test push
build: libs ## The program
	@[ -e package.lock ] || blood pkg lock
	@\$(BLOOD_LIB)/scripts/build_window.py $name.main target/$name

check: libs ## Types, style and tests
	@blood check && blood lint $name && blood test $name

push: check libs-pushed ## make push M='why'
	@lab repo push . -m "\$(M)"
M
echo "made $name in $to. Now: cd $to && make"
