#!/usr/bin/env bash
# Takes captures without a window on the desktop: Godot on a virtual X display (xvfb-run, software
# Vulkan, Forward+), one capture run on the machine at a time (other sessions queue on the lock).
#   tools/capture.sh <shot>[,<shot>…] [more user args, e.g. --capture-body=rime, --capture-clean (no HUD)]
# CAPTURE_SIZE sets the window (default 1280x720; the store's shots are 1920x1080, tools/store_shots.sh).
# Writes captures/<shot>.png. About two minutes a shot (1 to 2 fps). --fixed-fps 60 makes every frame
# 1/60 s of game time, so the frame counts the shots wait (Shots.SETTLE, --capture-wait) cover the same
# game time as on a GPU at 60 fps; without it a slow frame runs up to eight physics steps and a shot in
# motion (liftoff) is taken far later than posed.
set -euo pipefail
cd "$(dirname "$0")/.."
[ $# -ge 1 ] || { echo "usage: tools/capture.sh <shot>[,<shot>…] [user args]" >&2; exit 2; }
shots=$1
shift
size=${CAPTURE_SIZE:-1280x720}
# The title's shots (Menu.SHOTS: menu, credits…) are taken on the title screen, which shows only when the
# run asks for that one shot; in a batch with the game's shots the game was taken in their place (v14 Q2).
# Each runs on its own, the game's together after them.
title=$(sed -n 's/^const SHOTS := {\(.*\)}$/\1/p' game/menu.gd | grep -o '"[a-z_]*":' | tr -d '":')
runs=()
rest=()
IFS=, read -ra asked <<<"$shots"
for s in "${asked[@]}"; do
	if grep -qx -- "$s" <<<"$title"; then runs+=("$s"); else rest+=("$s"); fi
done
if [ ${#rest[@]} -gt 0 ]; then runs+=("$(IFS=,; echo "${rest[*]}")"); fi
exec 9>/tmp/outhold-capture.lock
flock 9
for run in "${runs[@]}"; do
	xvfb-run -a -s "-screen 0 ${size}x24" \
		godot --path . --fixed-fps 60 --resolution "$size" -- --capture="$run" "$@"
done
