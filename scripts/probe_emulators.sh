#!/bin/bash
# Probe: core per console (PlayStation, Nintendo, Sega, PSP) per macOS x86_64 e versione minima di macOS.
set -uo pipefail
W=$(mktemp -d); cd "$W"
minos() { otool -arch x86_64 -l "$1" 2>/dev/null | grep -A4 -E "LC_VERSION_MIN_MACOSX|LC_BUILD_VERSION" | grep -E "version|minos" | head -1 | awk '{print $2}'; }
for c in pcsx_rearmed swanstation mednafen_psx \
         nestopia mesen fceumm snes9x bsnes mupen64plus_next parallel_n64 mgba gambatte sameboy melonds desmume citra \
         genesis_plus_gx picodrive mednafen_saturn yabause flycast \
         ppsspp; do
  if curl -sfL -o c.zip "https://buildbot.libretro.com/nightly/apple/osx/x86_64/latest/${c}_libretro.dylib.zip"; then
    unzip -oq c.zip; f=${c}_libretro.dylib
    extra=$(otool -L $f | tail -n +2 | grep -vE "libSystem|libc\+\+|/usr/lib/libobjc|libz|libiconv|/System/Library/Frameworks/(OpenGL|Cocoa|Foundation|CoreFoundation|AppKit|IOKit|CoreAudio|AudioToolbox|AudioUnit|CoreVideo|Metal|QuartzCore)" | awk '{print $1}' | tr '\n' ' ')
    echo "RISULTATO $c minimo=$(minos $f) MB=$(( $(stat -f%z $f) / 1048576 )) extra=[$extra]"
    rm -f $f c.zip
  else echo "RISULTATO $c non disponibile"; fi
done
