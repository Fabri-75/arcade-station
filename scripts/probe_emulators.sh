#!/bin/bash
# Probe Fase 5: struttura di RetroArch e avvio headless di un gioco gratuito.
set -uo pipefail
W=$(mktemp -d); cd "$W"
curl -sfL -o ra.dmg https://buildbot.libretro.com/stable/1.22.2/apple/osx/x86_64/RetroArch.dmg
MP=$(hdiutil attach -nobrowse -readonly ra.dmg | tail -1 | awk -F'\t' '{print $NF}')
cp -R "$MP/RetroArch.app" . ; hdiutil detach "$MP" -quiet
echo "=== Struttura ==="; find RetroArch.app -maxdepth 3 | head -40
echo "=== assets.zip (cartelle principali) ==="
unzip -l RetroArch.app/Contents/Resources/assets.zip | awk '{print $4}' | cut -d/ -f1 | sort | uniq -c | sort -rn | head -20
unzip -l RetroArch.app/Contents/Resources/assets.zip | grep -i "autoconfig.*\(dualshock\|ps4\|sony\|wireless controller\)" | head -10
unzip -l RetroArch.app/Contents/Resources/assets.zip | grep -iE "shaders.*crt" | head -10
/usr/libexec/PlistBuddy -c Print RetroArch.app/Contents/Info.plist | head -30
echo "=== Rosetta ==="; arch -x86_64 /usr/bin/true && echo "rosetta OK" || echo "rosetta NO"
for c in fbneo; do curl -sfL -o c.zip "https://buildbot.libretro.com/nightly/apple/osx/x86_64/latest/${c}_libretro.dylib.zip" && unzip -oq c.zip; done
curl -sfL -o gridlee.zip https://www.mamedev.org/roms/gridlee/gridlee.zip
cat > test.cfg <<CFG
video_driver = "gl"
menu_driver = "rgui"
audio_driver = "null"
video_fullscreen = "false"
config_save_on_exit = "false"
screenshot_directory = "$W/shots"
savefile_directory = "$W/saves"
system_directory = "$W/system"
log_verbosity = "true"
CFG
mkdir -p shots saves system
echo "=== Avvio headless gridlee (FBNeo) ==="
./RetroArch.app/Contents/MacOS/RetroArch --verbose -L fbneo_libretro.dylib --config test.cfg --max-frames=400 --max-frames-ss --max-frames-ss-path="$W/shots/gridlee.png" gridlee.zip > ra.log 2>&1 &
PID=$!; for i in $(seq 1 90); do kill -0 $PID 2>/dev/null || break; sleep 1; done; kill $PID 2>/dev/null; wait $PID; echo "exit=$?"
grep -iE "error|fail|warn|loaded|core|content|video|screenshot" ra.log | head -40
ls -la shots
for f in shots/*.png; do [ -f "$f" ] && { sips -s format jpeg -Z 800 "$f" --out g.jpg >/dev/null; echo "=====BEGIN game====="; base64 -b 76 -i g.jpg; echo "=====END game====="; }; done
echo FINE
