#!/bin/sh
# Lets the computer fight and saves stills at the given frames.  Usage: GODOT=/path tools/play.sh 200,600 [seed]
cd "$(dirname "$0")/.." || exit 1
exec timeout 900 xvfb-run -a -s "-screen 0 1920x1080x24" "${GODOT:-godot}" --path . --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 -- --bot --snap="$1" --seed="${2:-1}" $3
