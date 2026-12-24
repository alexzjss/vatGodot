#!/bin/sh
cd "$(dirname "$0")/.."
for s in "reaper cage 1.2" "mamon net 1.2" "guardian tide 2.0" "gadreel cage 1.3" "cronos dial 2.2"; do
  timeout 400 xvfb-run -a -s "-screen 0 1920x1080x24" "$GODOT" --path . --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 --script tools/mech_shot.gd -- $s 2>&1 | grep -E 'SCRIPT|at:' | head -3
done
ls build/m_*
