#!/bin/bash
# Verifica quali versioni di RetroArch e dei core libretro girano su macOS 10.15 (x86_64).
set -uo pipefail
W=$(mktemp -d); cd "$W"

minos() { vtool -arch x86_64 -show-build "$1" 2>/dev/null | awk '/minos/{print $2}'; }

echo "=== Versioni stabili RetroArch ==="
curl -sL https://buildbot.libretro.com/stable/ | grep -oE 'href="/stable/[0-9.]+/"' | sed 's/.*stable\///;s/\/"//' | sort -V | tail -8

for V in $(curl -sL https://buildbot.libretro.com/stable/ | grep -oE 'href="/stable/[0-9.]+/"' | sed 's/.*stable\///;s/\/"//' | sort -V | tail -4); do
  echo "=== RetroArch $V ==="
  curl -sL "https://buildbot.libretro.com/stable/$V/apple/osx/" | grep -oE 'href="[^"]+"' | grep -iv "\.\./" | head -20
  for flavor in universal x86_64; do
    LIST=$(curl -sL "https://buildbot.libretro.com/stable/$V/apple/osx/$flavor/" | grep -oE 'href="[^"]+\.dmg"' | sed 's/href="//;s/"//')
    for f in $LIST; do
      URL="https://buildbot.libretro.com$f"; case "$f" in http*) URL="$f";; esac
      echo "--- $URL"
      curl -sfL -o ra.dmg "$URL" || { echo "download fallito"; continue; }
      ls -la ra.dmg | awk '{print "dimensione:", $5}'
      MP=$(hdiutil attach -nobrowse -readonly ra.dmg | tail -1 | awk -F'\t' '{print $NF}')
      APP=$(ls -d "$MP"/*.app | head -1)
      echo "app: $APP"
      /usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" "$APP/Contents/Info.plist" 2>/dev/null | sed 's/^/LSMinimumSystemVersion: /'
      BIN="$APP/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
      lipo -info "$BIN"
      echo "minos x86_64: $(minos "$BIN")"
      for fw in "$APP"/Contents/Frameworks/*; do [ -e "$fw" ] && echo "framework: $(basename "$fw")"; done
      hdiutil detach "$MP" -quiet; rm -f ra.dmg
    done
  done
done

echo "=== Core libretro (nightly, x86_64) ==="
for c in fbneo mame2003_plus mame2010 mame vice_x64sc vice_x64 frodo; do
  if curl -sfL -o c.zip "https://buildbot.libretro.com/nightly/apple/osx/x86_64/latest/${c}_libretro.dylib.zip"; then
    unzip -oq c.zip; D="${c}_libretro.dylib"
    echo "$c: $(ls -la "$D" | awk '{print $5}') byte, minos=$(minos "$D"), $(lipo -archs "$D")"
    rm -f c.zip "$D"
  else echo "$c: non disponibile"; fi
done

echo "=== ROM gratuite mamedev.org ==="
curl -sL https://www.mamedev.org/roms/ | grep -oE 'href="[^"]+"' | sort -u | head -60

echo "=== libretro-database (dat) ==="
curl -sfI "https://raw.githubusercontent.com/libretro/FBNeo/master/dats/FinalBurn%20Neo%20(ClrMame%20Pro%20XML%2C%20Arcade%20only).dat" | head -1
curl -sfI "https://raw.githubusercontent.com/libretro/mame2003-plus-libretro/master/metadata/mame2003-plus.xml" | head -1
echo FINE
