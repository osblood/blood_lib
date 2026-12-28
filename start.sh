#!/usr/bin/env bash
# Gets all Blood repos, installs what this machine lacks, and says what you can do next.
#   start.sh          safe to call again: it then brings everything up to date
#   start.sh list     only shows which repos there are
# A new machine:  lab repo pull blood_code/blood_lib && ~/hero/code/blood_lib/start.sh
set -euo pipefail

# What the Forge has; without an answer, those we know.
repos() {
    local found
    found=$(lab repo list blood_code/ --json 2>/dev/null | grep -oE '"blood_code/[A-Za-z0-9_.-]+"' | tr -d '"' | sort -u) || true
    if [ -n "$found" ]; then echo "$found"; else
        for r in home lib office oschema foundry publisher skills; do echo "blood_code/blood_$r"; done
    fi
}

main() {
    command -v lab > /dev/null || { echo "first install lab: it gets the repos" >&2; exit 1; }
    local here code all r name out failed="" about new
    here=$(cd "$(dirname "$0")" && pwd); code=$(dirname "$here")
    all=$(repos)
    case ${1:-} in
    "") ;;
    list) echo "$all"; exit 0 ;;
    *) sed -n '2,5p' "$0" >&2; exit 2 ;;
    esac

    echo "Repos, in $code:"
    for r in $all; do
        name=${r#*/}
        new=; [ -d "$code/$name/.git" ] || new=1
        # What you have not committed stays as it is.
        if out=$(lab repo pull "$r" --no-commit 2>&1) && [ -d "$code/$name/.git" ]; then
            about=$(sed -n 's/^description *= *"\(.*\)"/\1/p' "$code/$name/hero_repo.toml" 2>/dev/null | head -1)
            # A new one is for work on development; one that you had keeps its branch.
            [ -z "$new" ] || [ "$(git -C "$code/$name" branch --show-current)" = development ] ||
                lab repo branch development "$code/$name" --no-commit > /dev/null 2>&1 || failed="$failed $name(not on development)"
            printf '  ok      %-16s %s\n' "$name" "$about"
        else
            printf '  FAILED  %-16s %s\n' "$name" "$(echo "$out" | tail -1)" >&2; failed="$failed $name"
        fi
    done
    echo
    "$here/scripts/setup.sh" "$here" || { echo "Install what is MISSING, and call this again." >&2; exit 1; }
    cat <<T

Start here:
  cd $code/blood_office && make ui     opens a Word file in the office
  make                                 in any of these repos: what it can do
  cd $code/blood_lib && make mcp       lets Claude see and use the windows
  cd $code/blood_skills && make install     teaches Claude the language and our repos

To read: $code/blood_home, and docs/ in each repo.
T
    [ -z "$failed" ] || { echo "Not brought up to date:$failed" >&2; exit 1; }
}
main "$@"; exit
