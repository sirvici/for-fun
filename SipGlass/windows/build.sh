#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p build
zig rc -c 65001 -fo build/sip.res sip.rc
zig cc -target x86_64-windows-gnu -std=c11 -Wall -Wextra -Werror -O2 -s -municode \
  -Wl,--subsystem,windows sip.c build/sip.res -luser32 -lshell32 -lgdi32 -lole32 -lcomctl32 \
  -o build/SipGlass.exe
