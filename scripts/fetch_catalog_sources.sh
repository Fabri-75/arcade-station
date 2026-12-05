#!/bin/bash
# Scarica le fonti open source del catalogo giochi e genera Resources/catalog.bin.
set -euo pipefail
cd "$(dirname "$0")/.."
SRC=build/catalog-src
mkdir -p "$SRC" Resources
RAW=https://raw.githubusercontent.com
fetch() { curl -sSfL --retry 3 -o "$SRC/$1" "$2"; echo "   $1: $(wc -c < "$SRC/$1") byte"; }
echo "==> Download fonti catalogo"
fetch fbneo.dat "$RAW/libretro/FBNeo/master/dats/FinalBurn%20Neo%20(ClrMame%20Pro%20XML%2C%20Arcade%20only).dat"
fetch mame2003-plus.xml "$RAW/libretro/mame2003-plus-libretro/master/metadata/mame2003-plus.xml"
fetch catver.ini "$RAW/libretro/mame2003-plus-libretro/master/metadata/catver.ini"
fetch history.dat "$RAW/libretro/mame2003-plus-libretro/master/metadata/history.dat"
fetch c64.rdb "$RAW/libretro/libretro-database/master/rdb/Commodore%20-%2064.rdb"
echo "==> Generazione catalogo"
python3 -I scripts/gen_catalog.py "$SRC" Resources/catalog.bin
