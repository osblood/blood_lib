#!/usr/bin/env bash
# How a repo gets its libraries. It works on a clone of blood_lib in target/, so this checkout, with
# whatever is open in it, stays as it is.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
at=$here/target/use
bad() { echo "wrong: $*" >&2; exit 1; }
rm -rf "$at"; mkdir -p "$at/app"
# With what lies here now, also when it is not committed.
git clone -q "$here" "$at/blood_lib" 2>/dev/null
rsync -a --delete --exclude=/.git --exclude=/target --exclude=/.blood "$here/" "$at/blood_lib/"
g() { git -C "$at/blood_lib" "$@"; }
g add -A; g -c user.name=test -c user.email=test@localhost commit -q --allow-empty -m test
first=$(g rev-parse HEAD)
cd "$at/app"
cp ../blood_lib/scripts/lib.mk .
printf 'include lib.mk\n' > Makefile
printf 'Workspace { toolchain: "0.0.28", members: ["app", "lib/rpcbin", "lib/command_line"] }\n' > workspace.blood
export BLOOD_LIB=$at/blood_lib
# `sed -i` is not the same on Linux and macOS.
edit() { sed "$1" workspace.blood > workspace.new && mv workspace.new workspace.blood; }
m() { make --no-print-directory "$@"; }

m libs
[ "$(ls lib)" = "$(printf 'command_line\nrpcbin')" ] || bad "lib/ has $(ls lib)"
m libs-check > /dev/null
[ ! -w lib/rpcbin/proto.blood ] || [ "$(id -u)" = 0 ] || bad "the mirror can be written"
# A change there comes in at once, and is seen as not committed.
echo "// more" >> ../blood_lib/lib/rpcbin/proto.blood
touch ../blood_lib/lib/rpcbin/extra.blood
m libs
grep -q '// more' lib/rpcbin/proto.blood && [ -e lib/rpcbin/extra.blood ] || bad "a change does not come in"
grep -q 'and changes' lib/.from || bad "lib/.from does not name the changes"
m libs-check > /dev/null 2>&1 && bad "libs-check takes what is not committed"
m libs-pushed > /dev/null 2>&1 && bad "libs-pushed takes what is not committed"
# One new file, and nothing else; and a library that is not committed at all.
g checkout -q -- lib; m libs
m libs-check > /dev/null 2>&1 && bad "libs-check does not see a new file"
g rm -rq --cached lib/rpcbin; g -c user.name=test -c user.email=test@localhost commit -q -m without
m libs-check > /dev/null 2>&1 && bad "libs-check takes a library that is not committed"
g reset -q --mixed "$first"
echo "// more" >> ../blood_lib/lib/rpcbin/proto.blood; m libs
# What is not used any more goes away; what is not there is named.
g checkout -q -- lib; g clean -fdq lib
edit 's/, "lib\/command_line"//'; m libs
[ "$(ls lib)" = rpcbin ] || bad "command_line is still there"
edit 's/"lib\/rpcbin"/"lib\/rpcbin", "lib\/none"/'
out=$(m libs 2>&1) && bad "a library that does not exist"; [[ $out == *"no lib/none"* ]] || bad "it said: $out"
edit 's/, "lib\/none"//'
# Without a version of Blood it says what to add.
edit 's/toolchain: "0.0.28", //'
out=$(m libs 2>&1) && bad "no toolchain"; [[ $out == *'add this to workspace.blood'* ]] || bad "it said: $out"
edit 's/{ members/{ toolchain: "0.0.28", members/'
# A library of the repo itself, named in lib.own, is not looked for here, not compared and not removed.
mkdir -p lib/ours; echo "// ours" > lib/ours/package.blood; echo ours > lib.own
edit 's/"lib\/rpcbin"/"lib\/rpcbin", "lib\/ours"/'; m libs
[ "$(cat lib/ours/package.blood)" = "// ours" ] && [ -e lib/rpcbin/package.blood ] || bad "a library of its own is lost"
rm -rf lib/ours lib.own; edit 's/, "lib\/ours"//'
# A lib/ that somebody made is never written over.
rm -rf lib; mkdir -p lib/mine; touch lib/mine/x
m libs > /dev/null 2>&1 && bad "it wrote over a lib/ of ours"; [ -e lib/mine/x ] || bad "a file is lost"
# What is newer on the Forge comes in by itself. Not over open work, not with LIB_NEWEST=0.
rm -rf lib; git clone -q --bare ../blood_lib ../forge.git; branch=$(g branch --show-current)
g remote set-url origin "$at/forge.git"; g fetch -q; g branch -q -u "origin/$branch"
git clone -q ../forge.git ../other; o() { git -C ../other -c user.name=test -c user.email=test@localhost "$@"; }
newer() { echo "// $1" >> ../other/lib/rpcbin/proto.blood; o commit -qam "$1"; o push -q; }
has() { grep -q "// $1" lib/rpcbin/proto.blood; }
newer one; m libs LIB_NEWEST=0; ! has one || bad "LIB_NEWEST=0 took it"
m libs LIB_NEWEST=1 > /dev/null; has one || bad "the newest is not taken"
# A repo on main gets main of blood_lib, the newest, and the checkout there stays where it is. The other levels too.
git init -q -b main .
o checkout -q -b main; newer level_main 2>/dev/null || o push -qu origin main; o checkout -q "$branch"
m libs LIB_NEWEST=1 > /dev/null; has level_main || bad "a repo on main does not get main"
[[ $(cat lib/.from) == *" main" ]] && [ "$(g branch --show-current)" = "$branch" ] || bad "lib/.from says $(cat lib/.from)"
m libs-check > /dev/null || bad "libs-check does not compare with main"
git checkout -q -b integration
[ "$branch" = integration ] || { out=$(m libs 2>&1); [[ $out == *"no branch integration yet"* ]] && ! has level_main || bad "no integration: $out"; }
rm -rf .git
newer two; echo "// open" >> ../blood_lib/README.md
out=$(m libs LIB_NEWEST=1 2>&1); [[ $out == *"1 commits behind"* ]] && ! has two || bad "over open work: $out"
g checkout -q -- README.md; g remote set-url origin "$at/nowhere.git"
out=$(m libs LIB_NEWEST=1 2>&1) || bad "it does not build without the Forge"; [[ $out == *"cannot ask"* ]] || bad "it said: $out"
# A library that lives with its program comes from the repo of that one, beside blood_lib.
mkdir -p ../blood_mycelium/lib/mycelium_node; n() { git -C ../blood_mycelium -c user.name=test -c user.email=test@localhost "$@"; }
echo "// node" > ../blood_mycelium/lib/mycelium_node/package.blood; n init -q; n add -A; n commit -qm node
edit 's/"lib\/rpcbin"/"lib\/rpcbin", "lib\/mycelium_node"/'; m libs > /dev/null
grep -q '// node' lib/mycelium_node/package.blood || bad "mycelium_node does not come from its repo"
m libs-check > /dev/null || bad "libs-check does not take mycelium_node"
mkdir -p lib/mycelium_node/openssl; touch lib/mycelium_node/openssl/x; m libs > /dev/null; m libs-check > /dev/null || bad "libs-check compares openssl/"
[ -e lib/mycelium_node/openssl/x ] || bad "openssl/ is gone"
m libs-pushed > /dev/null 2>&1 && bad "libs-pushed takes a mycelium_node that is not pushed"
echo "// more" >> ../blood_mycelium/lib/mycelium_node/package.blood; m libs > /dev/null
m libs-check > /dev/null 2>&1 && bad "libs-check takes a mycelium_node that is not committed"
echo "ok: a repo gets its libraries"
