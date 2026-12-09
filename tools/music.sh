#!/usr/bin/env bash
# Cuts the score's recorded cues (Score.recording) from CC0 music (the tracks in godot/audio/LICENSES.md,
# saved as $SRC/<cue>/<file>) with tools/sounds.sh's loop cutter: LENGTH seconds from START, the end
# crossfaded into the start so it loops without a seam, brought to the mean loudness the synth's own render
# of the cue has (so Score.CUES' levels mix them as before), into godot/audio/music/<cue>.ogg.
# Run from the repo root: tools/music.sh [cue …]
set -eu
cd "$(dirname "$0")/.."
# cue|source file|start (s)|length (s)|loudness (dB, mean: the synth render's)
export SOURCES='
title|oga_yd_out_there.ogg|0|120|-15.1
explore_outhold|oga_tsorthan_abandoned_planet_loop.flac|0|115|-15.2
explore_alive|oga_vitalezzz_gravity_turn_calm.flac|0|120|-14.9
explore_cinder|oga_tsorthan_dark_ambient_drone_loop.flac|0|120|-15.8
explore_rime|oga_tsorthan_crystal_caverns_refraction_loop.flac|0|120|-16.8
explore_verdance|oga_mintodog_joyful_jungle_bpm140.ogg|0|85|-17.1
explore_belt|oga_tinyworlds_space_graveyard.wav|0|120|-15.1
home|fs679738_seth_calming_piano_loop_60bpm.mp3|0|109|-15.1
combat|oga_mintodog_space_battle_bpm130.ogg|0|88|-16.5
boss|oga_juhani_junkala_epic_boss_battle_loop.wav|0|120|-16.7
ending|oga_vitalezzz_star_on_the_horizon.wav|0|120|-15.5
'
export SRC=${SRC:-/tmp/v14/music_src} OUT=godot/audio/music FADE=${FADE:-3}
exec tools/sounds.sh "$@"
