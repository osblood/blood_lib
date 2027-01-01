#!/usr/bin/env bash
# Brings libraries of blood_lib into a repo. Blood only takes packages that lie inside the repo, and no
# links, so lib/ there is a mirror: git-ignored, read-only, made again at each `make`.
#   use.sh REPO          fills REPO/lib with the libraries that its workspace.blood names as "lib/..."
#   use.sh REPO check    fails when lib/ is not what blood_lib has committed
#   use.sh REPO pushed   fails when that is not on the Forge too: nobody else could build the repo
# Nothing is pinned: it first brings blood_lib up to date (newest.sh), then takes what lies there, also when that is not committed.
# A repo on development, integration or main gets the libraries of that same branch. Is blood_lib on another branch, then they come
# out of git, from the newest commit of the Forge, and the checkout stays as it is. LIB_BRANCH=<name> takes what lies there.
# A repo can have libraries of its own in lib/ too: it names them in REPO/lib.own, one on a line, and has
# them in Git. Those are never taken from here, never compared, and never removed.
set -euo pipefail
from=$(cd "$(dirname "$0")/.." && pwd)
repo=$(cd "$1" && pwd)
[ "$repo" != "$from" ] || { echo "this is blood_lib itself" >&2; exit 2; }
lib=$repo/lib
own=$(grep -oE '^[A-Za-z0-9_.-]+' "$repo/lib.own" 2>/dev/null || true)
is_own() { [ -n "$own" ] && grep -qxF -- "$1" <<< "$own"; }
names=$(grep -o '"lib/[A-Za-z0-9_.-]*"' "$repo/workspace.blood" | tr -d '"' | sed 's|^lib/||' | sort -u | while read -r n; do is_own "$n" || echo "$n"; done)
[ -n "$names" ] || { echo "$repo/workspace.blood has no members in lib/" >&2; exit 2; }
if [ -d "$lib" ] && [ ! -e "$lib/.from" ] && [ -n "$(ls -A "$lib" | while read -r n; do is_own "$n" || echo "$n"; done)" ]; then
    echo "$lib has files that are not from blood_lib: move them first" >&2; exit 1
fi
here() { git -C "$from" "$@"; }
# The commit to take the libraries from, or nothing for what lies there.
rev=
level() {
    local want
    [ -z "${LIB_BRANCH:-}" ] || return 0
    want=$(git -C "$repo" branch --show-current 2>/dev/null) || return 0
    case $want in development|integration|main) ;; *) return 0 ;; esac
    [ "$want" != "$(here branch --show-current)" ] || return 0
    if here rev-parse -q --verify "origin/$want" > /dev/null; then rev=origin/$want
    else echo "note: blood_lib has no branch $want yet; building with its $(here branch --show-current)" >&2; fi
}
poraui_dir=${PORAUI_DIR:-$(cd "$from/.." && pwd)/poraui}
poraui_git() { git -C "$poraui_dir" "$@"; }
# Map lib/<name> -> "<ref>:<path>" in ../poraui, or empty if this is a blood_lib package.
#   hero_*   -> legacy v0.2.0 hero.* namespace (branch v0.2.0-blood-0.0.26)
#   poraui_* -> current poraui.* namespace (branch development / HEAD)
poraui_spec() {
    case "$1" in
        hero_core)      echo "v0.2.0-blood-0.0.26:packages/core" ;;
        hero_theme)     echo "v0.2.0-blood-0.0.26:packages/theme" ;;
        hero)           echo "v0.2.0-blood-0.0.26:packages/components" ;;
        hero_scene)     echo "v0.2.0-blood-0.0.26:packages/scene" ;;
        hero_capture)   echo "v0.2.0-blood-0.0.26:packages/headless" ;;
        poraui_core)    echo "HEAD:bindings/blood/packages/core" ;;
        poraui_theme)   echo "HEAD:bindings/blood/packages/theme" ;;
        poraui)         echo "HEAD:bindings/blood/packages/components" ;;
        poraui_scene)   echo "HEAD:bindings/blood/packages/scene" ;;
        poraui_capture) echo "HEAD:bindings/blood/packages/headless" ;;
        *)              echo "" ;;
    esac
}
# Its openssl/ is of this Mac, put there by the build: it is not compared and not removed.
# A library that lives with its program, in the lib/ of another repo beside this one. As it lies there; with its own branch.
home_of() { case "$1" in mycelium|mycelium_node|edge_seal|fast_relay|supernode_net|node_program) echo "$(cd "$from/.." && pwd)/blood_mycelium" ;; esac; }
ensure_home() {
    [ -d "$1/.git" ] || lab repo pull "blood_code/$(basename "$1")"
    [ -d "$1/.git" ] || { echo "$(basename "$1") is not in $1: run lab repo pull blood_code/$(basename "$1")" >&2; exit 1; }
}
ensure_poraui() {
    [ -d "$poraui_dir/.git" ] || lab repo pull blood_code/poraui
    [ -d "$poraui_dir/.git" ] || { echo "poraui is not in $poraui_dir: run lab repo pull blood_code/poraui" >&2; exit 1; }
}
# take NAME FOLDER [REV]: one library as it lies there, or of a commit
take() {
    local pspec home
    home=$(home_of "$1")
    if [ -n "$home" ]; then
        [ -f "$home/lib/$1/package.blood" ] || { echo "$(basename "$home") has no lib/$1" >&2; exit 1; }
        mkdir -p "$2"; mirrors+=("$home/lib/$1" "$2"); return
    fi
    pspec=$(poraui_spec "$1")
    if [ -n "$pspec" ]; then
        ensure_poraui
        mkdir -p "$2"
        local pref=${pspec%%:*} ppath=${pspec#*:}
        if [ "$pref" = "HEAD" ] && [ -f "$poraui_dir/$ppath/package.blood" ]; then
            mirrors+=("$poraui_dir/$ppath" "$2")
        else
            poraui_git rev-parse --verify -q "$pref" >/dev/null || poraui_git fetch -q origin "$pref:$pref" 2>/dev/null || true
            poraui_git cat-file -e "$pref:$ppath" 2>/dev/null || { echo "poraui has no $ppath at $pref" >&2; exit 1; }
            local new=$lib/.new
            rm -rf "$new"; mkdir -p "$new"
            poraui_git archive "$pref:$ppath" | tar -x -C "$new"
            "$from/scripts/mirror.py" --read-only "$new" "$2"
            rm -rf "$new"
        fi
        return
    fi
    mkdir -p "$2"
    if [ -n "${3:-}" ]; then
        here cat-file -e "$3:lib/$1" 2>/dev/null || { echo "blood_lib has no lib/$1 at $3 (fetch it first?)" >&2; exit 1; }
        # Through a folder beside it, so that what did not change keeps its time.
        local new=$lib/.new
        rm -rf "$new"; mkdir -p "$new"
        here archive "$3:lib/$1" | tar -x -C "$new"
        "$from/scripts/mirror.py" --read-only "$new" "$2"
        rm -rf "$new"
    else
        [ -f "$from/lib/$1/package.blood" ] || { echo "blood_lib has no lib/$1" >&2; exit 1; }
        mirrors+=("$from/lib/$1" "$2")
    fi
}
case ${2:-fill} in
fill)
    "$from/scripts/newest.sh" "$from"
    if grep -qE "^(poraui|hero)(_|$)" <<< "$names"; then "$from/scripts/newest.sh" "$poraui_dir"; fi
    for n in $names; do home=$(home_of "$n"); [ -z "$home" ] || { ensure_home "$home"; "$from/scripts/newest.sh" "$home"; }; done
    level
    mkdir -p "$lib"
    touch "$lib/.from"
    mirrors=()
    for n in $names; do take "$n" "$lib/$n" "$rev"; done
    [ "${#mirrors[@]}" = 0 ] || "$from/scripts/mirror.py" --read-only --keep openssl "${mirrors[@]}"
    for d in "$lib"/*/; do n=$(basename "$d"); is_own "$n" || grep -qxF "$n" <<< "$names" || rm -rf "${lib:?}/$n"; done
    if [ -n "$rev" ]; then echo "$(here rev-parse "$rev") ${rev#origin/}"
    else echo "$(here rev-parse HEAD 2>/dev/null || echo none) $(here branch --show-current)$([ -z "$(here status --porcelain -- lib)" ] || echo ' and changes')"; fi > "$lib/.from"
    ;;
check)
    level; at=${rev:-HEAD}
    for n in $names; do
        home=$(home_of "$n")
        if [ -n "$home" ]; then
            ensure_home "$home"
            there=$(git -C "$home" ls-tree -r "HEAD:lib/$n" 2>/dev/null | awk '{print $3, $4}' | sort)
            ours=$(cd "$lib/$n" 2>/dev/null && find . -path ./openssl -prune -o -type f -print | sed 's|^\./||' | while read -r f; do echo "$(git hash-object --no-filters "$f") $f"; done | sort) || true
            [ -n "$there" ] && [ "$there" = "$ours" ] || { echo "lib/$n is not what $(basename "$home") has committed" >&2; exit 1; }
            continue
        fi
        pspec=$(poraui_spec "$n")
        if [ -n "$pspec" ]; then
            ensure_poraui
            pref=${pspec%%:*} ppath=${pspec#*:}
            poraui_git cat-file -e "$pref:$ppath" 2>/dev/null || { echo "lib/$n ($ppath) is not committed in poraui ($pref)" >&2; exit 1; }
            there=$(poraui_git ls-tree -r --name-only "$pref:$ppath" | sort)
            ours=$(cd "$lib/$n" 2>/dev/null && find . -type f | sed 's|^\./||' | sort) || true
            [ "$there" = "$ours" ] || { echo "lib/$n has other files than poraui ($pref) has committed" >&2; exit 1; }
            continue
        fi
        here cat-file -e "$at:lib/$n" 2>/dev/null || { echo "lib/$n is not committed in blood_lib" >&2; exit 1; }
        there=$(here ls-tree -r --name-only "$at:lib/$n" | sort)
        ours=$(cd "$lib/$n" 2>/dev/null && find . -type f | sed 's|^\./||' | sort) || true
        [ "$there" = "$ours" ] || { echo "lib/$n has other files than blood_lib has committed:" >&2; diff <(echo "$there") <(echo "$ours") >&2 || true; exit 1; }
        while read -r f; do
            here show "$at:lib/$n/$f" | cmp -s - "$lib/$n/$f" || { echo "lib/$n/$f is not what blood_lib has committed" >&2; exit 1; }
        done <<< "$there"
    done
    echo "lib/ is blood_lib $(here rev-parse --short "$at") ($([ -n "$rev" ] && echo "${rev#origin/}" || here branch --show-current))"
    ;;
pushed)
    [ -z "$(here status --porcelain -- lib)" ] || { echo "blood_lib has changes that are not committed: push it first" >&2; exit 1; }
    [ -n "$(here branch -r --contains HEAD)" ] || { echo "the commit of blood_lib is not pushed: push it first" >&2; exit 1; }
    for n in $names; do
        home=$(home_of "$n"); [ -n "$home" ] || continue
        [ -z "$(git -C "$home" status --porcelain -- "lib/$n")" ] && [ -n "$(git -C "$home" branch -r --contains HEAD)" ] || { echo "lib/$n of $(basename "$home") is not pushed: push it first" >&2; exit 1; }
    done
    "$0" "$repo" check
    ;;
*) sed -n '2,12p' "$0" >&2; exit 2 ;;
esac
