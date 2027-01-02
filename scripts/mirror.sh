#!/usr/bin/env bash
# Makes folders the same as others: mirror.sh [--read-only] [--keep NAME] FROM TO [FROM TO ...]
# Only what differs is written, and keeps its time, so nothing is built again without a reason. NAME in TO is left alone.
# In shell, because hlab itself is built with it. Not rsync: that of macOS knows other options.
set -euo pipefail
export LC_ALL=C
mode='u+w' keep=
while :; do case ${1:-} in
    --read-only) mode='a-w'; shift ;;
    --keep) keep=$2; shift 2 ;;
    *) break ;;
esac; done
[ $# -gt 0 ] && [ $(($# % 2)) = 0 ] || { sed -n '2,4p' "$0" >&2; exit 2; }

# What differs between two folders, each as its path below them.
differs() {
    local line rel code=0 said
    said=$(diff -rq "$1" "$2") || code=$?
    [ "$code" -lt 2 ] || { echo "cannot compare $1 and $2" >&2; return 1; }
    [ -n "$said" ] || return 0
    while IFS= read -r line; do
        case $line in
            "Only in $1"*) rel=${line#"Only in $1"} ;;
            "Only in $2"*) rel=${line#"Only in $2"} ;;
            "Files $1/"*) line=${line#"Files $1"}; rel=": ${line%%" and $2/"*}"; rel=": ${rel#: /}" ;;
            "File $1/"*) line=${line#"File $1"}; rel=": ${line%%" is a "*}"; rel=": ${rel#: /}" ;;
            *) echo "cannot read what diff says: $line" >&2; return 1 ;;
        esac
        # `/sub: name`, or `: name` at the top.
        case $rel in ": "*) rel=${rel#: } ;; *) rel=${rel#/}; rel=${rel/: //} ;; esac
        [ -n "$keep" ] && case $rel in "$keep"|"$keep"/*) continue ;; esac
        printf '%s\n' "$rel"
    done <<< "$said"
}

while [ $# -gt 0 ]; do
    from=${1%/} to=${2%/}; shift 2
    [ -d "$from" ] || { echo "$from is not there" >&2; exit 1; }
    mkdir -p "$to"
    todo=$(differs "$from" "$to")
    if [ -n "$todo" ]; then
        while IFS= read -r f; do
            rm -rf "${to:?}/$f"
            [ ! -e "$from/$f" ] || cp -RLp "$from/$f" "$to/$f"
        done <<< "$todo"
        left=$(differs "$from" "$to")
        [ -z "$left" ] || { echo "$to is not the same as $from: $left" >&2; exit 1; }
    fi
    if [ "$mode" = a-w ]; then find "$to" ${keep:+-path "$to/$keep" -prune -o} -type f -perm -u+w -exec chmod a-w {} +
    else find "$to" ${keep:+-path "$to/$keep" -prune -o} -type f ! -perm -u+w -exec chmod u+w {} +; fi
done
