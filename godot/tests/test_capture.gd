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


func test_title_shots_run_apart_from_the_game() -> void:
	# v14 Q2: the title screen shows only for a run asking for one title shot (Menu.SHOTS), so capture.sh
	# takes each of those on its own and the game's shots together after; it finds them in Menu.SHOTS.
	var text := FileAccess.get_file_as_string(SCRIPT)
	check(text.contains("const SHOTS := {") and text.contains("game/menu.gd"), "capture.sh doesn't read the title's shots from Menu.SHOTS")
	check(text.contains("for run in"), "capture.sh takes a batch in one run")
	check(FileAccess.get_file_as_string("res://game/menu.gd").contains("\nconst SHOTS := {"), "Menu.SHOTS isn't one line capture.sh can read")
