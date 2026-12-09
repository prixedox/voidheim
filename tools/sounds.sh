#!/usr/bin/env bash
# Cuts the ambience loops (VoidSynth.recording) from CC0 recordings (Freesound's previews of the sounds in
# godot/audio/LICENSES.md, saved as $SRC/<name>/<file>): takes LENGTH seconds from START, makes the end
# flow into the start (the last FADE seconds crossfaded over the first, so the loop has no seam), evens its
# loudness and writes godot/audio/loops/<name>.ogg. Credits: godot/audio/LICENSES.md.
# Run from the repo root: tools/sounds.sh [name …]
set -eu
cd "$(dirname "$0")/.."
SRC=${SRC:-/tmp/v13/sfx_src}
OUT=${OUT:-godot/audio/loops}
FADE=${FADE:-2}
# name|source file|start (s)|length (s)|loudness (dB, mean); tools/music.sh hands in its own table (and
# SRC, OUT, FADE) through the environment.
SOURCES=${SOURCES:-'
wind|wind_fs697217.mp3|1|38|-24
rain|rain_fs167034.mp3|0.5|25|-24
storm|storm_fs405601.mp3|5|40|-20
breath|breath_fs256519.mp3|0|15.5|-22
thruster|thruster_fs347576.mp3|0.5|21|-20
heartbeat|heartbeat_fs146765.mp3|2|30|-22
crickets|crickets_fs175020.mp3|1|40|-26
frogs|frogs_fs135561.mp3|1|40|-26
lava|lava_fs474852.mp3|0.5|38|-24
ice|ice_fs737896.mp3|1|40|-26
jungle|jungle_fs424763.mp3|1|40|-26
void|void_fs234316.mp3|1|40|-26
birds|birds_fs440807.mp3|2|40|-26
war_drums|war_drums_fs209546.mp3|0|14.8|-18
'}
mkdir -p "$OUT"
want=("$@")
while IFS='|' read -r name file start length level; do
	[ -z "$name" ] && continue
	if [ ${#want[@]} -gt 0 ] && [[ ! " ${want[*]} " == *" $name "* ]]; then
		continue
	fi
	src="$SRC/$name/$file"
	tmp=$(mktemp --suffix=.wav)
	ffmpeg -nostdin -loglevel error -y -ss "$start" -t "$length" -i "$src" -ac 2 -ar 44100 "$tmp"
	end=$(awk "BEGIN{print $length-$FADE}")
	mean=$(ffmpeg -nostdin -hide_banner -i "$tmp" -af volumedetect -f null - 2>&1 | sed -n 's/.*mean_volume: \(.*\) dB/\1/p')
	gain=$(awk "BEGIN{print $level-($mean)}")
	ffmpeg -nostdin -loglevel error -y -i "$tmp" -filter_complex "\
[0]atrim=$FADE:$end,asetpts=PTS-STARTPTS[body];\
[0]atrim=$end:$length,asetpts=PTS-STARTPTS[tail];\
[0]atrim=0:$FADE,asetpts=PTS-STARTPTS[head];\
[tail][head]acrossfade=d=$FADE:c1=qsin:c2=qsin[seam];\
[body][seam]concat=n=2:v=0:a=1,volume=${gain}dB,alimiter=limit=0.9[out]" \
		-map "[out]" -c:a libvorbis -q:a 4 "$OUT/$name.ogg"
	rm -f "$tmp"
	echo "sound $name"
done <<< "$SOURCES"
