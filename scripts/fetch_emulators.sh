#!/bin/bash
# Prepara build/Emulators: RetroArch 1.22.2 (x86_64, gira su macOS 10.13+) senza la grafica dei menu,
# profili controller, file info dei core, shader GLSL (filtri CRT) e i core: arcade (FBNeo, MAME 2003-Plus), C64 (VICE),
# PlayStation (PCSX ReARMed), Nintendo (Nestopia, Snes9x, Mupen64Plus-Next, Gambatte, mGBA, DeSmuME), Sega (Genesis Plus GX).
# Tutti verificati con scripts/probe_emulators.sh: richiedono macOS 10.15 o precedente.
set -euo pipefail
CORES="fbneo mame2003_plus vice_x64sc pcsx_rearmed nestopia snes9x mupen64plus_next gambatte mgba desmume genesis_plus_gx swanstation"
cd "$(dirname "$0")/.."
RA_VERSION=1.22.2
OUT=build/Emulators
STAMP="retroarch-$RA_VERSION-portable-signed-console2"
if [ -f "$OUT/VERSION" ] && grep -q "^$STAMP" "$OUT/VERSION" && [ -x "$OUT/RetroArch.app/Contents/MacOS/RetroArch" ]; then
  echo "Emulatori già pronti: $(cat "$OUT/VERSION")"; exit 0
fi
rm -rf "$OUT" build/ra-tmp && mkdir -p "$OUT/cores" "$OUT/assets" build/ra-tmp
cd build/ra-tmp

echo "==> RetroArch $RA_VERSION"
curl -sSfL --retry 3 -o ra.dmg "https://buildbot.libretro.com/stable/$RA_VERSION/apple/osx/x86_64/RetroArch.dmg"
MP=$(hdiutil attach -nobrowse -readonly ra.dmg | tail -1 | awk -F'\t' '{print $NF}')
cp -R "$MP/RetroArch.app" ../Emulators/
hdiutil detach "$MP" -quiet
ASSETS=../Emulators/RetroArch.app/Contents/Resources/assets.zip
INFOS=""; for c in $CORES; do INFOS="$INFOS info/${c}_libretro.info"; done
unzip -q "$ASSETS" "autoconfig/*" $INFOS \
  "shaders/shaders_glsl/crt/*" "shaders/shaders_glsl/scanlines/*" "shaders/shaders_glsl/stock.glsl" -d ../Emulators/assets || true
rm -f "$ASSETS"
# Modalità portatile: RetroArch usa ~/Library/Application Support invece di ~/Documents
# (su Catalina scrivere in Documenti fa comparire una richiesta di permesso).
/usr/libexec/PlistBuddy -c "Add :RAPortableInstall bool true" ../Emulators/RetroArch.app/Contents/Info.plist
# Teniamo solo i profili controller per macOS (hid) e quelli generici.
find ../Emulators/assets/autoconfig -mindepth 1 -maxdepth 1 -type d ! -name hid ! -name mfi -exec rm -rf {} +

echo "==> Core"
for c in $CORES; do
  curl -sSfL --retry 3 -o c.zip "https://buildbot.libretro.com/nightly/apple/osx/x86_64/latest/${c}_libretro.dylib.zip"
  unzip -oq c.zip -d ../Emulators/cores
done
# Vincolo Catalina: nessun core deve richiedere una versione di macOS successiva alla 10.15.
for d in ../Emulators/cores/*.dylib; do
  m=$(otool -arch x86_64 -l "$d" | grep -A4 -E "LC_VERSION_MIN_MACOSX|LC_BUILD_VERSION" | grep -E " version | minos " | head -1 | awk '{print $2}')
  echo "   $(basename "$d"): macOS minimo $m"
  case "$m" in 10.*) ;; *) echo "ERRORE: $(basename "$d") richiede macOS $m (oltre Catalina)"; exit 1;; esac
done
# Firma ad-hoc di RetroArch (Info.plist modificato) e dei core: senza firma valida macOS li blocca.
codesign --force --deep --sign - ../Emulators/RetroArch.app
for d in ../Emulators/cores/*.dylib; do codesign --force --sign - "$d"; done
codesign --verify --deep --strict ../Emulators/RetroArch.app && echo "firma RetroArch valida"
cd ../..
rm -rf build/ra-tmp
echo "$STAMP $(date -u +%Y-%m-%d)" > "$OUT/VERSION"
echo "Emulatori pronti: $(cat "$OUT/VERSION")"
du -sh "$OUT" "$OUT"/* "$OUT"/cores/* "$OUT"/assets/* | sed 's/^/   /'
ls "$OUT/assets/autoconfig/hid" | grep -iE "sony|ps4|dualshock|wireless" | sed 's/^/   profilo: /' || true
