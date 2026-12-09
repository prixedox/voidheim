## Captures without a window (v14 W4): tools/capture.sh runs on a virtual display at a fixed 60 frames a
## second of game time, one run at a time, so a slow software frame doesn't move a shot in motion.
extends TestCase

const SCRIPT := "res://tools/capture.sh"


func test_captures_run_on_a_virtual_display_at_fixed_frames() -> void:
	var text := FileAccess.get_file_as_string(SCRIPT)
	check(text != "", "%s is missing" % SCRIPT)
	var run := ""
	for line in text.split("\n"):
		if not line.begins_with("#") and (line.contains("xvfb-run") or line.contains("godot --path")):
			run += line
	for part: String in ["flock", "xvfb-run", "--fixed-fps 60"]:
		check(run.contains(part), "%s doesn't run Godot with %s" % [SCRIPT, part])
