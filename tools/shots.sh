#!/usr/bin/env bash
# Cuts the recorded one-shots and footsteps (VoidSynth.SHOT_TAKES) from CC0 recordings (Freesound's
# previews of the sounds in godot/audio/LICENSES.md, saved as $SRC/<name>/<file>): each take is LENGTH
# seconds from START, made mono at the engine's 22050 Hz, trimmed of the silence before it, faded in and
# out a few ms so it can't click, and brought to the same peak; written to godot/audio/shots/<name>_<take>.wav
# (16-bit, imported uncompressed so the game can hand its samples to SoundBank).
# Run from the repo root: tools/shots.sh [name …]
set -eu
cd "$(dirname "$0")/.."
SRC=${SRC:-/tmp/v14/sfx_src}
OUT=godot/audio/shots
# name|take|source file|start (s)|length (s)|peak (dB)
TAKES='
swing|0|fs389590_swing_woosh.mp3|0.000|0.380|-5
swing|1|fs420670_strong_melee_swing.mp3|0.000|0.410|-5
swing|2|fs60013_whoosh.mp3|0.000|0.490|-5
hit_rock|0|fs233630_pickaxe_2_wav.mp3|0.272|0.364|-4
hit_rock|1|fs233633_pickaxe_1_wav.mp3|0.236|0.381|-4
hit_rock|2|fs431019_stone_hit.mp3|0.000|0.234|-4
hit_rock|3|fs504959_a_nh.mp3|0.000|0.492|-4
break_rock|0|fs522099_concrete_smash_2.mp3|0.000|1.340|-3
break_rock|1|fs524312_rock_destroy.mp3|0.000|1.117|-3
hit_plate|0|fs201094_deep_metal_clang.mp3|0.000|1.180|-6
hit_plate|1|fs364706_metal_hit.mp3|0.000|0.700|-6
hit_plate|2|fs406562_hit_metallic_01_wav.mp3|0.000|0.207|-6
hit_flesh|0|fs269232_punch_2.mp3|0.000|0.570|-4
hit_flesh|1|fs276600_body_hit_wav.mp3|0.190|0.501|-4
hit_flesh|2|fs528834_meaty_splosh.mp3|0.000|0.700|-4
hit_flesh|3|fs641046_gore_impact_lot_of_heart.mp3|0.000|0.700|-4
hurt|0|fs257709_grunt_2_wav.mp3|0.230|0.650|-8
hurt|1|fs547209_voice_adultmale_paingrunts_09_wav.mp3|0.000|0.380|-8
kill|0|fs159669_watermelon_squelch4_wav.mp3|0.000|1.200|-4
kill|1|fs392883_hard_candy_bone_crunch.mp3|0.000|0.881|-4
kill|2|fs414296_goresplat_wav.mp3|0.000|1.200|-4
dig|0|fs213005_shovel_wav.mp3|0.240|0.360|-6
dig|1|fs560957_shovel_sand_gravel_snow.mp3|0.266|0.325|-6
dig|2|fs651292_digging_in_wet_course_sand_1.mp3|0.000|0.430|-6
dig|3|fs651293_digging_in_wet_course_sand_2.mp3|0.000|0.780|-6
clunk|0|fs640204_heavy_metal_thud_on_ground.mp3|0.000|0.810|-6
clunk|1|fs668993_single_big_impact_industrial_press_wav.mp3|0.295|0.745|-6
click|0|fs278205_switch_flip_1.mp3|0.000|0.151|-12
click|1|fs566176_flicking_a_switch.mp3|0.000|0.150|-12
click|2|fs815493_mechanical_switch_latch_02.mp3|0.000|0.250|-12
hiss|0|fs131302_release_air_pffft_wav.mp3|0.000|1.600|-8
hiss|1|fs234782_steam_hiss.mp3|0.000|1.530|-8
hiss|2|fs425090_pressurized_door_opening.mp3|0.000|1.420|-8
splash|0|fs398032_splash.mp3|0.000|1.200|-6
splash|1|fs442773_big_water_splash.mp3|0.000|1.200|-6
eat|0|fs447916_disgusting_chewing_wav.mp3|0.000|0.800|-10
eat|1|fs521253_eatingsfx_wav.mp3|0.000|0.332|-10
eat|2|fs548367_chewing_crunch_cornflakes_knuspern_schnu.mp3|0.860|0.399|-10
impact|0|fs332668_big_thud2_wav.mp3|0.000|0.570|-3
impact|1|fs417994_body_fall_wav.mp3|0.000|1.000|-3
impact|2|fs504626_body_fall_v_hvy_dirt.mp3|0.000|1.000|-3
thunder|0|fs193170_thunder.mp3|0.738|4.000|-2
thunder|1|fs436790_thunder_clap.mp3|0.000|4.000|-2
thunder|2|fs475094_thunder3_ogg.mp3|0.000|3.590|-2
rumble|0|fs199803_quake_short_wav.mp3|0.000|4.000|-4
rumble|1|fs222521_cracking_earthquake_cracking_soil_cracki.mp3|0.000|4.000|-4
launch|0|fs521377_rocket_launch.mp3|0.000|1.470|-3
meteor_fall|0|fs719426_missile_or_bomb_incoming_whoosh_and_expl.mp3|0.000|6.000|-3
boost|0|fs540068_missile_blast_3.mp3|0.000|1.200|-6
boost|1|fs753138_compressed_air_short_9.mp3|0.000|0.820|-6
boost|2|fs763148_jumpjet.mp3|0.000|1.200|-6
boost|3|fs879512_thruster.mp3|0.000|1.200|-6
charge|0|fs172631_power_up_charge_remix_of_legolunatic_s_c.mp3|0.000|1.060|-8
charge|1|fs588242_laser_charge_up.mp3|0.000|1.170|-8
glob_spit|0|fs238864_squirt_wav.mp3|0.566|0.148|-6
glob_spit|1|fs477782_spitting_a_watermelon_seed.mp3|0.000|0.150|-6
glob_spit|2|fs751338_slime_attack_1.mp3|0.000|0.500|-6
glob_splat|0|fs360942_splat_ogg.mp3|0.000|0.454|-6
glob_splat|1|fs445109_mud_splat.mp3|0.000|0.420|-6
glob_splat|2|fs495118_wet_splat_1_mp3.mp3|0.000|0.516|-6
windup_crawler|0|fs106126_creaturechitter_wav.mp3|0.000|0.670|-6
windup_crawler|1|fs758900_insects_madagascar_hissing_cockroach_sho.mp3|0.000|0.596|-6
windup_crawler|2|fs760564_insect.mp3|0.000|0.350|-6
windup_crawler|3|fs800277_insect_animal_growl_chitter.mp3|0.337|1.200|-6
windup_stalker|0|fs204610_monster_snarl_3_wav.mp3|0.000|1.569|-4
windup_stalker|1|fs342204_beast_snarling.mp3|0.000|1.600|-4
windup_stalker|2|fs442815_goblin_snarl.mp3|0.000|1.600|-4
windup_boss|0|fs489901_scary_monster_roar_2.mp3|0.000|1.600|-3
windup_boss|1|fs132874_monster_short_roar_wav.mp3|0.000|1.312|-3
windup_boss|2|fs320345_dino_hiss_dragon_roar.mp3|3.000|1.600|-3
windup_wyrm|0|fs320345_dino_hiss_dragon_roar.mp3|0.000|1.000|-4
windup_wyrm|1|fs665084_cracking_ice_mp3.mp3|0.450|1.000|-4
windup_wyrm|2|fs269111_hissing.mp3|0.200|1.100|-4
windup_spitter|0|fs672941_slimy_burp.mp3|1.500|0.900|-4
windup_spitter|1|fs672941_slimy_burp.mp3|0.000|1.000|-4
windup_borer|0|fs347149_stone_block_drag_wood_grind_wav.mp3|0.000|1.000|-4
windup_borer|1|fs530988_moving_stone_platform_wav.mp3|0.000|1.000|-4
windup_borer|2|fs743244_move_stone_rune_2.mp3|0.000|0.565|-4
boss_roar|0|fs398908_monster_roar_2_wav.mp3|1.377|3.000|-2
boss_roar|1|fs476083_cloverfield_roar_wav.mp3|0.000|3.000|-2
boss_roar|2|fs85568_dragon_roar_wav.mp3|0.000|1.819|-2
exhale|0|fs333577_exhale.mp3|0.000|1.900|-10
step_dirt|0|fs353799_footsteps_6_dirt_shoe_wav.mp3|0.327|0.298|-14
step_dirt|1|fs353799_footsteps_6_dirt_shoe_wav.mp3|1.314|0.435|-14
step_dirt|2|fs353799_footsteps_6_dirt_shoe_wav.mp3|2.278|0.402|-14
step_dirt|3|fs521588_hiking_boot_footsteps_on_gravel.mp3|0.093|0.349|-14
step_dirt|4|fs521588_hiking_boot_footsteps_on_gravel.mp3|0.851|0.325|-14
step_dirt|5|fs521588_hiking_boot_footsteps_on_gravel.mp3|1.556|0.332|-14
step_rock|0|fs521590_hiking_boot_footsteps_on_stone.mp3|0.091|0.139|-14
step_rock|1|fs521590_hiking_boot_footsteps_on_stone.mp3|0.688|0.118|-14
step_rock|2|fs521590_hiking_boot_footsteps_on_stone.mp3|1.803|0.140|-14
step_rock|3|fs813622_footsteps_stone_rock_concrete_cement.mp3|0.000|0.240|-14
step_rock|4|fs813622_footsteps_stone_rock_concrete_cement.mp3|1.037|0.200|-14
step_rock|5|fs813622_footsteps_stone_rock_concrete_cement.mp3|2.204|0.195|-14
step_snow|0|fs181497_footstep_snow4.mp3|0.000|0.500|-14
step_snow|1|fs181497_footstep_snow4.mp3|2.034|0.327|-14
step_snow|2|fs543385_foot_steps_snow_heavy_wav.mp3|0.000|0.500|-14
step_snow|3|fs543385_foot_steps_snow_heavy_wav.mp3|1.134|0.500|-14
step_snow|4|fs543385_foot_steps_snow_heavy_wav.mp3|2.548|0.500|-14
step_metal|0|fs394036_footsteps_on_metal.mp3|0.275|0.450|-13
step_metal|1|fs394036_footsteps_on_metal.mp3|1.527|0.450|-13
step_metal|2|fs394036_footsteps_on_metal.mp3|2.469|0.450|-13
step_metal|3|fs50724_footsteps_metallic_muffled_louder_wav.mp3|0.107|0.450|-13
step_metal|4|fs50724_footsteps_metallic_muffled_louder_wav.mp3|5.082|0.121|-13
step_water|0|fs106395_puddlewalk_wav.mp3|0.000|0.600|-13
step_water|1|fs106395_puddlewalk_wav.mp3|2.308|0.600|-13
step_water|2|fs106395_puddlewalk_wav.mp3|4.726|0.600|-13
step_water|3|fs861369_splashing_footsteps_shallow_water.mp3|0.127|0.275|-13
step_water|4|fs861369_splashing_footsteps_shallow_water.mp3|0.729|0.419|-13
step_water|5|fs861369_splashing_footsteps_shallow_water.mp3|1.252|0.402|-13
'
mkdir -p "$OUT"
want=("$@")
while IFS='|' read -r name take file start length peak; do
	[ -z "$name" ] && continue
	if [ ${#want[@]} -gt 0 ] && [[ ! " ${want[*]} " == *" $name "* ]]; then
		continue
	fi
	tmp=$(mktemp --suffix=.wav)
	ffmpeg -nostdin -loglevel error -y -ss "$start" -t "$length" -i "$SRC/$name/$file" -ac 1 -ar 22050 \
		-af "silenceremove=start_periods=1:start_threshold=-45dB,afade=t=in:d=0.004" "$tmp"
	dur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$tmp")
	top=$(ffmpeg -nostdin -hide_banner -i "$tmp" -af volumedetect -f null - 2>&1 | sed -n 's/.*max_volume: \(.*\) dB/\1/p')
	gain=$(awk "BEGIN{print $peak-($top)}")
	fade=$(awk "BEGIN{d=$dur*0.25; if (d>0.08) d=0.08; print d}")
	start_fade=$(awk "BEGIN{print $dur-$fade}")
	ffmpeg -nostdin -loglevel error -y -i "$tmp" -af "volume=${gain}dB,afade=t=out:st=$start_fade:d=$fade" \
		-c:a pcm_s16le "$OUT/${name}_$take.wav"
	rm -f "$tmp"
	echo "shot ${name}_$take"
done <<< "$TAKES"
