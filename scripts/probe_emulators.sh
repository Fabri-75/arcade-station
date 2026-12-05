#!/bin/bash
# Verifica dettagliata: versione minima macOS di RetroArch e core, giochi gratuiti mamedev.org.
set -uo pipefail
W=$(mktemp -d); cd "$W"

vermin() {  # stampa la versione minima macOS (LC_BUILD_VERSION o LC_VERSION_MIN_MACOSX)
  otool -arch x86_64 -l "$1" 2>/dev/null | awk '/LC_VERSION_MIN_MACOSX/{f=1} /LC_BUILD_VERSION/{g=1} f&&/version/{print "min="$2; f=0} g&&/minos/{print "min="$2; g=0}' | head -1
}

echo "=== RetroArch 1.22.2 x86_64 ==="
curl -sfL -o ra.dmg https://buildbot.libretro.com/stable/1.22.2/apple/osx/x86_64/RetroArch.dmg
MP=$(hdiutil attach -nobrowse -readonly ra.dmg | tail -1 | awk -F'\t' '{print $NF}')
APP="$MP/RetroArch.app"
echo "binario: $(vermin "$APP/Contents/MacOS/RetroArch")"
echo "dipendenze non di sistema:"; otool -L "$APP/Contents/MacOS/RetroArch" | tail -n +2 | grep -vE "^\s+(/usr/lib|/System)" || echo "   nessuna"
ls "$APP/Contents/Frameworks" 2>/dev/null | sed 's/^/framework: /'
for f in "$APP"/Contents/Frameworks/*/Versions/A/* "$APP"/Contents/Frameworks/*.dylib; do [ -f "$f" ] && echo "$(basename "$f"): $(vermin "$f")"; done 2>/dev/null
du -sh "$APP"; du -sh "$APP"/Contents/Resources/* 2>/dev/null | sort -h | tail -6
"$APP/Contents/MacOS/RetroArch" --version 2>&1 | head -3
"$APP/Contents/MacOS/RetroArch" --help 2>&1 | grep -E "^\s+-(L|c|f|-appendconfig|-fullscreen|-config|-verbose)" | head -10
hdiutil detach "$MP" -quiet

echo "=== Core x86_64 ==="
for c in fbneo mame2003_plus vice_x64sc mame; do
  curl -sfL -o c.zip "https://buildbot.libretro.com/nightly/apple/osx/x86_64/latest/${c}_libretro.dylib.zip" && unzip -oq c.zip
  D="${c}_libretro.dylib"
  echo "$c: $(vermin "$D")  deps: $(otool -L "$D" | tail -n +2 | grep -vE "^\s+(/usr/lib|/System)" | tr -d '\t' | tr '\n' ' ')"
  rm -f c.zip "$D"
done

echo "=== Pagina gioco gratuito mamedev ==="
curl -sL https://www.mamedev.org/roms/gridlee/ | sed 's/<[^>]*>/ /g' | tr -s ' \n' | grep -iE "licen|commercial|download|zip|distribut" | head -12
curl -sL https://www.mamedev.org/roms/gridlee/ | grep -oE 'href="[^"]+"' | grep -vE "css|_include|//|html|#|^href=\"/\"" | head -10
echo "=== Contenuto archivi gratuiti (nome crc) ==="
for g in gridlee robby supertnk; do
  Z=$(curl -sL "https://www.mamedev.org/roms/$g/" | grep -oE 'href="[^"]+\.zip"' | head -1 | sed 's/href="//;s/"//')
  echo "$g -> $Z"
  case "$Z" in http*) U="$Z";; /*) U="https://www.mamedev.org$Z";; *) U="https://www.mamedev.org/roms/$g/$Z";; esac
  curl -sfL -o g.zip "$U" && unzip -lv g.zip | awk 'NR>3 && $7 ~ /^[0-9a-f]{8}$/ {print "   " $8, $7, $1}'
  rm -f g.zip
done
echo FINE
