#!/usr/bin/env bash
# The store page's screenshots (v14 X1): the shots below, 1920x1080, no HUD, numbered in the order the page
# shows them, into build/store/ (git-ignored; made again, not kept). One at a time through capture.sh, about
# three minutes a shot. The list is docs/release/store.md's too.
set -euo pipefail
cd "$(dirname "$0")/.."
out=../build/store
mkdir -p "$out"
n=0
while read -r shot extra; do
	[ -z "$shot" ] && continue
	n=$((n + 1))
	# shellcheck disable=SC2086
	CAPTURE_SIZE=1920x1080 tools/capture.sh "$shot" --capture-clean $extra > "/tmp/outhold-store-$shot.log" 2>&1
	cp "captures/$shot.png" "$(printf '%s/%02d-%s.png' "$out" "$n" "$shot")"
	printf '%02d %s %s\n' "$n" "$shot" "$extra"
done << 'LIST'
arrival
stage_dead
airlock_open
base_night
factory
storm
ashfall --capture-body=cinder
snow --capture-body=rime
meteors --capture-body=shard_belt
liftoff
boss_slam
flood
LIST
