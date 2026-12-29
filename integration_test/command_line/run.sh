#!/usr/bin/env bash
# The standard command line, with a real program: under hero_proc, in screen, and without a hero_proc.
set -euo pipefail
cd "$(dirname "$0")/../.."
p=$PWD/target/bin/test_command_line_demo
# It is kept under the name of its file; its socket has the name of the service.
n=test_command_line_demo
s=test_blood_command_line
trap '"$p" --delete > /dev/null 2>&1 || true; rm -f "${PATH_VAR:-$HOME/hero/var}/command_line/$n.log"{,.screenrc}' EXIT
bad() { echo "wrong: $*" >&2; exit 1; }
# has WORDS COMMAND...: it ends well, and says WORDS
has() { local w=$1 out; shift; out=$("$@" 2>&1) || bad "$* gave $?: $out"; [[ $out == *"$w"* ]] || bad "$* said: $out"; }
# code N COMMAND...
code() { local w=$1 c=0; shift; "$@" > /dev/null 2>&1 || c=$?; [ $c = "$w" ] || bad "$* gave $c, not $w"; }

# round KEEPER [WORD...]: all commands once
round() {
    local by=$1; shift
    has "runs, in $by" "$p" --start "$@"
    has "runs already, in $by" "$p" --start
    has "running, in $by" "$p" --status
    has "\"by\":\"$by\"" "$p" --list --json
    has "is well" "$p" --health
    sleep 0.2
    has "it begins" "$p" --logs -n 50
    has "serving on" "$p" --logs -n 50
    has "runs, in $by" "$p" --restart "$@"
    has "is stopped" "$p" --stop
    code 3 "$p" --status
    has "did not run" "$p" --stop
    # It ended in good order, and by itself.
    has "stopping" "$p" --logs -n 50
    has "it ends well" "$p" --logs -n 50
}
"$p" --delete > /dev/null
# This one carries nothing, and says so.
code 1 "$p" --meta
round hero_proc
has "not kept any more" "$p" --delete
has "nothing of" "$p" --list
# Before, it was kept under the name of the service: that one goes, and only one runs.
hp=${PATH_ROOT:-$HOME/hero}/bin/hero_proc
old() { "$hp" -q service add $s --description "test of blood_lib" && "$hp" -q service add-job $s $s --exec "exec '$p' --server" --restart on-failure; }
kept() { "$hp" service list --format json | python3 -c 'import json,sys; print(*sorted(s["name"] for s in json.load(sys.stdin) if s["name"] in sys.argv[1:]))' $n $s; }
old && "$hp" -q service start $s
for _ in $(seq 50); do "$p" --health > /dev/null 2>&1 && break; sleep 0.1; done
has "running, in hero_proc" "$p" --status
has "runs already, in hero_proc" "$p" --start
has "runs, in hero_proc" "$p" --restart
[ "$(kept)" = $n ] || bad "after --restart hero_proc has: $(kept)"
"$p" --delete > /dev/null
old; has "runs, in hero_proc" "$p" --start
[ "$(kept)" = $n ] || bad "after --start hero_proc has: $(kept)"
old; "$p" --delete > /dev/null
[ -z "$(kept)" ] || bad "after --delete hero_proc has: $(kept)"
round screen --screen
has "not kept any more" "$p" --delete
[ ! -e "${PATH_SOCKETS:-$HOME/hero/var/sockets}/local/$s" ] || bad "the folder of the socket is left"
[ -z "$(screen -ls | grep "blood.$n")" ] || bad "a screen is left"
# Not told, but found out: here is no hero_proc.
( export PATH_ROOT=/none PATH=/usr/bin:/bin; round screen )
code 1 "$p" --start --screen fail
has "" "$p" --stop
out=$("$p" --start --screen fail 2>&1 || true); [[ $out == *"it cannot start"* ]] || bad "a failed start said: $out"
echo "ok: the command line, under hero_proc and in screen"
