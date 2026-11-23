## Play checks inside the real game: `godot --headless --path . -- --check=<name>` loads
## res://checks/<name>.gd once the main scene is up (the title screen for "menu"), awaits its run(scene),
## and quits 0 on "" or 1 with the reason. Does nothing unless asked.
extends Node


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check="):
			_run.call_deferred(arg.trim_prefix("--check="))


func _run(check_name: String) -> void:
	# The title screen hands over to the game scene first; the menu check stays on the title screen.
	while not (get_tree().current_scene is Main) and not (check_name == "menu" and get_tree().current_scene != null):
		await get_tree().process_frame
	var script := load("res://checks/%s.gd" % check_name) as GDScript
	if script == null:
		printerr("check %s: no such script res://checks/%s.gd" % [check_name, check_name])
		get_tree().quit(1)
		return
	var check: Object = script.new()
	var failure: String = await check.call("run", get_tree().current_scene)
	if failure == "":
		print("check %s passed" % check_name)
		get_tree().quit(0)
	else:
		printerr("check %s FAILED: %s" % [check_name, failure])
		get_tree().quit(1)
