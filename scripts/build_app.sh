#!/bin/bash
# Compila ARCADE STATION come .app universale (Intel + Apple Silicon), target macOS 10.15.
# Uso: scripts/build_app.sh [versione]
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:-0.7.0}"
BUILD="${GITHUB_RUN_NUMBER:-1}"
APP="build/ARCADE STATION.app"

echo "==> Compilazione (arm64 + x86_64, release)"
swift build -c release --arch arm64 --arch x86_64
BIN="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/ArcadeStation"

echo "==> Creazione bundle"
rm -rf "build/ARCADE STATION.app" build/*.zip && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/ArcadeStation"
sed -e "s/__VERSION__/$VERSION/" -e "s/__BUILD__/$BUILD/" Resources/Info.plist > "$APP/Contents/Info.plist"
[ -f Resources/AppIcon.icns ] && cp Resources/AppIcon.icns "$APP/Contents/Resources/" || true
if [ -d build/Emulators ]; then
  cp -R build/Emulators "$APP/Contents/Resources/Emulators"
else
  echo "ATTENZIONE: build/Emulators assente (esegui scripts/fetch_emulators.sh)" >&2
fi
if [ -f Resources/catalog.bin ]; then
  cp Resources/catalog.bin "$APP/Contents/Resources/"
else
  echo "ATTENZIONE: Resources/catalog.bin assente (esegui scripts/fetch_catalog_sources.sh)" >&2
fi

echo "==> Verifica compatibilità Catalina"
lipo -info "$APP/Contents/MacOS/ArcadeStation"
for arch in x86_64 arm64; do
  MINOS=$(vtool -arch "$arch" -show-build "$APP/Contents/MacOS/ArcadeStation" | awk '/minos/{print $2}')
  echo "   $arch: macOS minimo = $MINOS"
done
X86_MIN=$(vtool -arch x86_64 -show-build "$APP/Contents/MacOS/ArcadeStation" | awk '/minos/{print $2}')
if [ "$X86_MIN" != "10.15" ]; then
  echo "ERRORE: il binario Intel richiede macOS $X86_MIN invece di 10.15" >&2
  exit 1
fi
# Nessuna libreria dinamica oltre a quelle di sistema.
for arch in x86_64 arm64; do
  EXTRA=$(otool -arch "$arch" -L "$APP/Contents/MacOS/ArcadeStation" | grep -E "^[[:space:]]" \
          | grep -v -E "^[[:space:]]+(/usr/lib/|/System/Library/)" || true)
  if [ -n "$EXTRA" ]; then
    echo "ERRORE ($arch): dipendenze non di sistema trovate:" >&2; echo "$EXTRA" >&2; exit 1
  fi
done
echo "   dipendenze: solo librerie di sistema"

echo "==> Firma ad-hoc (necessaria per Apple Silicon)"
# I componenti annidati in Resources non sono coperti da --deep: verifichiamo che siano firmati.
if [ -d "$APP/Contents/Resources/Emulators/RetroArch.app" ]; then
  codesign --verify --deep --strict "$APP/Contents/Resources/Emulators/RetroArch.app" || {
    echo "ERRORE: firma di RetroArch non valida" >&2; exit 1; }
fi
codesign --force --deep --sign - "$APP"
codesign --verify --verbose "$APP"

echo "==> Archivio"
(cd build && ditto -c -k --sequesterRsrc --keepParent "ARCADE STATION.app" "ArcadeStation-$VERSION.zip")
echo "Fatto: build/ArcadeStation-$VERSION.zip"
