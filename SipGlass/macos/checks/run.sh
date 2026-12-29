#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for check in timer week desktop render; do
    cc -std=gnu11 -O2 -Wall -Wextra -Werror -Wno-unused-function -fsanitize=undefined "checks/$check.c" -o "$tmp/$check"
done
"$tmp/timer"
"$tmp/week"
"$tmp/desktop"
magick art/atlas.png -depth 8 "BGRA:$tmp/art.raw"
(cd "$tmp" && ./render art.raw)
python3 - "$tmp/art.raw" <<'PY'
import struct, sys, zlib
from pathlib import Path
raw=Path(sys.argv[1]).read_bytes()
expected=zlib.decompress(Path('Resources/Glass.dat').read_bytes())
w,h=struct.unpack_from('>II',Path('art/atlas.png').read_bytes(),16)
assert len(raw)==len(expected)==w*h*4
for i in range(0,len(raw),4):
 a=raw[i+3]
 assert a==expected[i+3]
 if a:
  for j in range(3): assert (raw[i+j]*a+127)//255==expected[i+j]
print("Passed: every rendered pixel in the macOS resource matches the artwork used in the preview.")
PY
