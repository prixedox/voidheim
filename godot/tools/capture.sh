#!/usr/bin/env bash
# Takes captures without a window on the desktop: Godot on a virtual X display (xvfb-run, software
# Vulkan, Forward+), one capture run on the machine at a time (other sessions queue on the lock).
#   tools/capture.sh <shot>[,<shot>…] [more user args, e.g. --capture-body=rime]
# Writes captures/<shot>.png. About two minutes a shot (1 to 2 fps). --fixed-fps 60 makes every frame
# 1/60 s of game time, so the frame counts the shots wait (Shots.SETTLE, --capture-wait) cover the same
# game time as on a GPU at 60 fps; without it a slow frame runs up to eight physics steps and a shot in
# motion (liftoff) is taken far later than posed.
set -euo pipefail
cd "$(dirname "$0")/.."
[ $# -ge 1 ] || { echo "usage: tools/capture.sh <shot>[,<shot>…] [user args]" >&2; exit 2; }
shots=$1
shift
exec flock /tmp/outhold-capture.lock xvfb-run -a -s "-screen 0 1280x720x24" \
	godot --path . --fixed-fps 60 -- --capture="$shots" "$@"
