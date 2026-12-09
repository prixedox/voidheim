## Captures without a window (v14 W4): tools/capture.sh runs on a virtual display at a fixed 60 frames a
## second of game time, one run at a time, so a slow software frame doesn't move a shot in motion.
extends TestCase

const SCRIPT := "res://tools/capture.sh"


func test_captures_run_on_a_virtual_display_at_fixed_frames() -> void:
	var text := FileAccess.get_file_as_string(SCRIPT)
	check(text != "", "%s is missing" % SCRIPT)
	var run := ""
	for line in text.split("\n"):
		if not line.begins_with("#"):
			run += line
	for part: String in ["flock", "xvfb-run", "--fixed-fps 60"]:
		check(run.contains(part), "%s doesn't run Godot with %s" % [SCRIPT, part])


func test_store_shots_are_full_hd_without_the_hud() -> void:
	# v14 X1: tools/store_shots.sh asks capture.sh for 1920x1080 with --capture-clean; capture.sh sizes the
	# window by CAPTURE_SIZE, and the shots hide the HUD on --capture-clean.
	var store := FileAccess.get_file_as_string("res://tools/store_shots.sh")
	check(store.contains("CAPTURE_SIZE=1920x1080") and store.contains("--capture-clean"), "store_shots.sh doesn't ask for 1920x1080 without the HUD")
	check(FileAccess.get_file_as_string(SCRIPT).contains("--resolution \"$size\""), "capture.sh doesn't size the window")
	check(FileAccess.get_file_as_string("res://game/shots.gd").contains("--capture-clean"), "the shots don't hide the HUD on --capture-clean")


func test_every_shot_runs_on_its_own() -> void:
	# v14 Q2, S1: in one run the state a shot left (the title screen a title shot needs, a boss fight, a
	# storm's hour, a story scene) showed in the shots after it, so capture.sh takes each in a run of its own.
	var text := FileAccess.get_file_as_string(SCRIPT)
	check(text.contains("read -ra runs") and text.contains("for run in \"${runs[@]}\""), "capture.sh takes a batch in one run")
	check(text.contains("--capture=\"$run\""), "capture.sh doesn't run each shot by itself")


func test_a_failed_run_is_tried_again_and_the_rest_go_on() -> void:
	# v14 S2: one crashed run stopped capture.sh, losing every shot after it.
	var text := FileAccess.get_file_as_string(SCRIPT)
	check(text.contains("for try in 1 2"), "capture.sh doesn't try a failed run again")
	check(text.contains("not captured:"), "capture.sh doesn't name the shots it lost")
