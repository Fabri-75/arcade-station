#!/bin/bash
# Probe: core PlayStation 1 / 2 per macOS x86_64 e versione minima di macOS.
set -uo pipefail
W=$(mktemp -d); cd "$W"
minos() { otool -arch x86_64 -l "$1" 2>/dev/null | grep -A4 -E "LC_VERSION_MIN_MACOSX|LC_BUILD_VERSION" | grep -E "version|minos" | head -1; }
for c in pcsx_rearmed mednafen_psx swanstation pcsx2 play; do
  echo "== core $c"
  if curl -sfL -o c.zip "https://buildbot.libretro.com/nightly/apple/osx/x86_64/latest/${c}_libretro.dylib.zip"; then
    unzip -oq c.zip; f=${c}_libretro.dylib; ls -la $f; lipo -info $f; echo "minimo: $(minos $f)"
    otool -L $f | grep -vE "libSystem|libc\+\+|/usr/lib/libobjc|libz" | head -8
  else echo "non disponibile"; fi
done
echo "== PCSX2 standalone (ultime release macOS)"
curl -s https://api.github.com/repos/PCSX2/pcsx2/releases?per_page=5 | python3 -c "
import json,sys
for r in json.load(sys.stdin):
    print(r['tag_name'], [a['name'] for a in r['assets'] if 'macos' in a['name'].lower()])" 
