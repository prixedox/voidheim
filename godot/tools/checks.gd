## Play checks inside the real game: `godot --headless --path . -- --check=<name>` loads
## res://checks/<name>.gd once the main scene is up (the title screen for "menu"), awaits its run(scene),
## and quits 0 on "" or 1 with the reason. A script error while it runs fails it too. Does nothing unless
## asked.
extends Node


## The first script error logged while a check runs. A check that hits one stops where it is, and its
## await hands back "", which would read as a pass. Logged from any thread, so behind a lock.
class ScriptErrors extends Logger:
	var _first := ""
	var _lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		_lock.lock()
		if _first == "":
			_first = "%s (%s:%d)" % [rationale if rationale != "" else code, file, line]
		_lock.unlock()

	func first() -> String:
		_lock.lock()
		var out := _first
		_lock.unlock()
		return out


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
	var errors := ScriptErrors.new()
	OS.add_logger(errors)
	var check: Object = script.new()
	var failure: String = await check.call("run", get_tree().current_scene)
	OS.remove_logger(errors)
	if errors.first() != "":
		failure = "hit a script error: %s" % errors.first()
	if failure == "":
		print("check %s passed" % check_name)
		get_tree().quit(0)
	else:
		printerr("check %s FAILED: %s" % [check_name, failure])
		get_tree().quit(1)
