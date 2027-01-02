#!/usr/bin/env bash
# scripts/mirror.sh: what is the same stays as it is, what differs is made the same, and what is kept is left alone.
set -euo pipefail
cd "$(dirname "$0")/.."
w=target/test_mirror; chmod -R u+w $w 2>/dev/null || true; rm -rf $w; mkdir -p $w/a/sub/deep $w/a/new/in $w/b/old $w/b/sub $w/b/was_dir $w/b/keep
bad() { echo "WRONG: $*"; exit 1; }
echo same > $w/a/same; echo same > $w/b/same; echo two > "$w/a/sub/with blank"; echo old > "$w/b/sub/with blank"
echo x > $w/a/sub/deep/x; echo n > $w/a/new/in/n; echo f > $w/a/was_dir; echo o > $w/b/old/o; echo mine > $w/b/keep/mine; echo run > $w/a/run; chmod 755 $w/a/run
mkdir $w/a/was_file; echo z > $w/a/was_file/z; echo file > $w/b/was_file
touch -t 202001010000 $w/a/* $w/a/sub/* $w/b/same; before=$(ls -li $w/b/same | awk '{print $1}')
scripts/mirror.sh --read-only --keep keep $w/a $w/b
diff -r -x keep $w/a $w/b || bad "not the same"
[ "$(cat $w/b/keep/mine)" = mine ] && [ -w $w/b/keep/mine ] || bad "what is kept was touched"
[ "$(ls -li $w/b/same | awk '{print $1}')" = "$before" ] || bad "a file that is the same was written again"
[ ! "$w/b/sub/with blank" -nt $w/a/same ] || bad "a file did not keep its time"
[ -x $w/b/run ] || bad "a program is no program any more"
[ -z "$(find $w/b -type f ! -path '*/keep/*' -perm -u+w)" ] || bad "not read-only"
scripts/mirror.sh --keep keep $w/a $w/b
[ -z "$(find $w/b -type f ! -perm -u+w)" ] || bad "still read-only"
echo changed > $w/a/same; mkdir -p $w/c; scripts/mirror.sh $w/a $w/b $w/a $w/c
[ "$(cat $w/b/same)" = changed ] && [ ! -e $w/b/keep ] && diff -r $w/a $w/c || bad "two at once"
if scripts/mirror.sh $w/none $w/b 2>/dev/null; then bad "a folder that is not there"; fi
chmod -R u+w $w; rm -rf $w
echo "mirror: all good"
