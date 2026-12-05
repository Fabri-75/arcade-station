#!/bin/bash
# Probe Fase 6: quali driver joypad contengono le build di RetroArch compatibili con Catalina.
set -uo pipefail
W=$(mktemp -d); cd "$W"
for v in x86_64 universal; do
  echo "################ RetroArch 1.22.2 $v"
  curl -sfL -o ra-$v.dmg "https://buildbot.libretro.com/stable/1.22.2/apple/osx/$v/RetroArch.dmg" || { echo "non disponibile"; continue; }
  MP=$(hdiutil attach -nobrowse -readonly ra-$v.dmg | tail -1 | awk -F'\t' '{print $NF}')
  ls "$MP"; APP=$(ls -d "$MP"/*.app | head -1); B="$APP/Contents/MacOS/$(defaults read "$APP/Contents/Info" CFBundleExecutable)"
  echo "binario: $B"; lipo -info "$B"
  for a in x86_64 arm64; do vtool -arch $a -show-build "$B" 2>/dev/null | grep -E "minos|platform" | sed "s/^/$a /"; done
  otool -arch x86_64 -L "$B" 2>/dev/null | grep -iE "GameController|IOKit|SDL" 
  echo "-- stringhe driver joypad:"; strings -a "$B" | grep -xE "mfi|hid|sdl2|null" | sort | uniq -c
  strings -a "$B" | grep -E "mFi Controller|\[MFI\]|network_remote_enable|Found joypad driver|input_joypad_driver" | sort -u | head
  hdiutil detach "$MP" -quiet
done
