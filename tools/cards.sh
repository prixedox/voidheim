#!/usr/bin/env bash
# Renders the journal's stills (v13 Y3, StageMoments.still) from the game itself: one per terraforming stage
# and one per kind of Holder writing, each posed by Shots._card, captured one at a time, then cut down to
# 480 x 270 JPEGs in godot/art/cards/. Each is taken 600 frames after its pose (--capture-settle), so the
# world has grown into its stage (plants, water, sky).
# Runs the Windows Godot build on a copy on a Windows disk (see CLAUDE.md); GODOT and COPY override that.
# Run from the repo root: tools/cards.sh [card …]
set -eu
cd "$(dirname "$0")/.."
GODOT=${GODOT:-/mnt/c/Users/prixe/Desktop/Overrun/Godot_v4.7.2-stable_win64.exe}
COPY=${COPY:-/mnt/c/tmp/outhold}
COPY_WIN=${COPY_WIN:-'C:\tmp\outhold'}
cards=("$@")
if [ ${#cards[@]} -eq 0 ]; then
	cards=(haze blue_sky thaw rain lakes moss grass trees breathable flowers insects fish animals living log_wreck log_probe log_vault)
fi
mkdir -p godot/art/cards
rsync -a --delete --exclude captures godot/ "$COPY/"
for c in "${cards[@]}"; do
	rm -f "$COPY/captures/card_$c.png"
	timeout 240 "$GODOT" --path "$COPY_WIN" --position 4000,4000 -- --capture=card_$c --capture-wait=900 --capture-settle=600 > /dev/null 2>&1 || true
	if [ ! -f "$COPY/captures/card_$c.png" ]; then
		echo "cards: $c was not captured" >&2
		exit 1
	fi
	ffmpeg -loglevel error -y -i "$COPY/captures/card_$c.png" -vf scale=480:270 -q:v 4 "godot/art/cards/$c.jpg"
	echo "card $c"
done
