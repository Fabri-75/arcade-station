#!/bin/bash
# Avvia l'app in modalità verifica CI e attende che si chiuda (max 60 s).
OUT="$1"; shift
"build/ARCADE STATION.app/Contents/MacOS/ArcadeStation" --ci-screenshot "$OUT" "$@" &
PID=$!
for i in $(seq 1 600); do kill -0 $PID 2>/dev/null || break; sleep 1; done
kill $PID 2>/dev/null || true
wait $PID; CODE=$?
ls -la "$OUT"
exit $CODE
