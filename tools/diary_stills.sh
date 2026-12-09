#!/usr/bin/env bash
# Renders the diary pages' stills (v14 Y3, StageMoments.DIARY_STILLS): the pages a stage or a Holder log
# opens show that one's card (tools/cards.sh); these are the rest, each from one of the game's capture
# shots (godot/game/shots.gd) on its world, taken one at a time with godot/tools/capture.sh without the HUD
# and cut down to 480 x 270 JPEGs in godot/art/cards/. About two minutes a still.
# Run from the repo root: tools/diary_stills.sh [still …]
set -eu
cd "$(dirname "$0")/../godot"
# still = shot [world]
declare -A SHOT=(
	[diary_start]="stage_dead" [diary_shelter]="base" [diary_queen]="queen" [diary_ship]="liftoff"
	[diary_cinder]="vista cinder" [diary_titan]="titan cinder" [diary_rime]="vista rime"
	[diary_verdance]="vista verdance" [diary_belt]="vista shard_belt" [diary_hulk]="hulk shard_belt"
	[diary_beacon]="beacon"
)
stills=("$@")
if [ ${#stills[@]} -eq 0 ]; then
	stills=(diary_start diary_shelter diary_queen diary_ship diary_cinder diary_titan diary_rime diary_verdance diary_belt diary_hulk diary_beacon)
fi
for s in "${stills[@]}"; do
	read -r shot world <<< "${SHOT[$s]}"
	args=(--capture-clean)
	[ -n "${world:-}" ] && args+=(--capture-body="$world")
	rm -f "captures/$shot.png"
	tools/capture.sh "$shot" "${args[@]}" > /dev/null 2>&1 || true
	if [ ! -f "captures/$shot.png" ]; then
		echo "diary_stills: $s ($shot) was not captured" >&2
		exit 1
	fi
	ffmpeg -loglevel error -y -i "captures/$shot.png" -vf scale=480:270 -q:v 4 "art/cards/$s.jpg"
	echo "still $s"
	world=""
done
