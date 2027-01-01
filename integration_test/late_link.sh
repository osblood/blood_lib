#!/usr/bin/env bash
# A window that is built with --late: linked to none of the window libraries, and it works as any other. First: make build.
set -euo pipefail
cd "$(dirname "$0")/.."
[ "$(uname -sm)" = "Linux x86_64" ] || { echo "late_link: only for Linux on Intel and AMD"; exit 0; }
P=target/ui-debug-example-late
scripts/build_window.py --late ui_debug_example.main $P
needs=$(readelf -d $P | sed -n 's/.*NEEDED.*\[\(.*\)\]/\1/p')
if echo "$needs" | grep -E 'wayland|xkb|xcb|harfbuzz|fontconfig|freetype|dbus'; then echo "WRONG: it still asks for these at its start"; exit 1; fi
echo "$needs" | grep -q libc.so || { echo "WRONG: readelf says nothing"; exit 1; }
python3 integration_test/window.py $P
echo "late_link: all good"
