#!/usr/bin/env bash
# A new repo with a window, from nothing: made, built with its own Makefile, and used.
set -euo pipefail
cd "$(dirname "$0")/.."
export BLOOD_LIB=$PWD
at=target/new_window
rm -rf $at/greeter_new $at/lib $at/{workspace.blood,package.lock,Makefile,hlab.toml,.gitignore}
scripts/new_window.sh $at greeter_new
make --no-print-directory -C $at build
python3 integration_test/window.py $at/target/greeter_new
