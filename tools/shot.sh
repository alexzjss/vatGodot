#!/bin/sh
# Renders one still of the game without a screen.  Usage: GODOT=/path/to/godot tools/shot.sh wide
cd "$(dirname "$0")/.." || exit 1
exec timeout 800 xvfb-run -a -s "-screen 0 1920x1080x24" "${GODOT:-godot}" --path . --rendering-driver vulkan --audio-driver Dummy -- --shot="$1"
