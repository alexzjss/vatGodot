#!/bin/sh
# every opponent for a while, bot against it: any script error is reported
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
for id in $(node -e 'console.log(Object.keys(require("./assets/data/bosses.json")).join(" "))'); do
  out=$(timeout 200 "$GODOT" --headless --path . --fixed-fps 60 -- --bot --foe=$id --frames=${1:-1800} --seed=1 2>&1)
  code=$?
  echo "$id exit=$code $(echo "$out" | grep -o 'boss_hp=[0-9/]*') $(echo "$out" | grep -E 'SCRIPT ERROR|^ERROR' -A1 | head -2 | tr '\n' ' ')"
done
