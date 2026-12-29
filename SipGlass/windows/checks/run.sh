#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for check in timer week render; do
    cc -std=c11 -O2 -Wall -Wextra -Werror -fsanitize=undefined "checks/$check.c" -o "$tmp/$check"
done
"$tmp/timer"
"$tmp/week"
magick art/atlas.png -depth 8 "BGRA:$tmp/art.raw"
(cd "$tmp" && ./render art.raw)
python3 checks/verify.py
