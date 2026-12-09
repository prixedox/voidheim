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
# Each shot runs in a Godot of its own (v14 S1): the shots are posed as if taken alone, and in one run the
# state one left (a boss fight, a storm's hour, a story scene, the title screen a title shot needs) showed
# in the shots after it. A run starts in about half a minute.
IFS=, read -ra runs <<<"$shots"
exec 9>/tmp/outhold-capture.lock
flock 9
# A run that fails (Godot now and then dies with signal 11 under load) is tried once more; the rest go on,
# and the shots still missing are named at the end (v14 S2: one crash lost every shot after it).
missing=()
for run in "${runs[@]}"; do
	for try in 1 2; do
		if xvfb-run -a -s "-screen 0 ${size}x24" \
			godot --path . --fixed-fps 60 --resolution "$size" -- --capture="$run" "$@"; then
			break
		fi
		[ "$try" = 2 ] && missing+=("$run")
	done
done
if [ ${#missing[@]} -gt 0 ]; then
	echo "not captured: ${missing[*]}" >&2
	exit 1
fi
