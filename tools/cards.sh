#!/usr/bin/env bash
# Renders the journal's stills (v13 Y3, StageMoments.still) from the game itself: one per terraforming stage
# and one per kind of Holder writing, each posed by Shots._card, captured one at a time with
# godot/tools/capture.sh (v14 Z3; it used to run the Windows build), then cut down to 480 x 270 JPEGs in
# godot/art/cards/. Each is taken 600 frames after its pose (--capture-settle), so the world has grown into
# its stage (plants, water, sky). About two minutes a still.
# Run from the repo root: tools/cards.sh [card …]
set -eu
cd "$(dirname "$0")/../godot"
cards=("$@")
if [ ${#cards[@]} -eq 0 ]; then
	cards=(haze blue_sky thaw rain lakes moss grass trees breathable flowers insects fish animals living log_wreck log_probe log_vault)
fi
for c in "${cards[@]}"; do
	rm -f "captures/card_$c.png"
	tools/capture.sh "card_$c" --capture-wait=900 --capture-settle=600 > /dev/null 2>&1 || true
	if [ ! -f "captures/card_$c.png" ]; then
		echo "cards: $c was not captured" >&2
		exit 1
	fi
	ffmpeg -loglevel error -y -i "captures/card_$c.png" -vf scale=480:270 -q:v 4 "art/cards/$c.jpg"
	echo "card $c"
done
