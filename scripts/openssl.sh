#!/usr/bin/env bash
# macOS has no OpenSSL to build with: this puts that of Homebrew in openssl/ of each package in REPO that asks for it there.
# Only the static library, so that the program also runs on a Mac without Homebrew. On another system it does nothing.
#   openssl.sh REPO
set -euo pipefail
cd "$1"
[ "$(uname -s)" = Darwin ] || exit 0
from=$(brew --prefix openssl@3 2>/dev/null || true)
[ -e "$from/lib/libcrypto.a" ] || { echo "OpenSSL 3 is not there: brew install openssl@3" >&2; exit 1; }
{ grep -ls 'openssl/include' ./*/package.blood lib/*/package.blood || true; } | while read -r p; do
    to=$(dirname "$p")/openssl
    cmp -s "$from/lib/libcrypto.a" "$to/lib/libcrypto.a" && continue
    rm -rf "$to"; mkdir -p "$to/include" "$to/lib"
    cp -RL "$from/include/openssl" "$to/include/"; cp -L "$from/lib/libcrypto.a" "$to/lib/"
done
