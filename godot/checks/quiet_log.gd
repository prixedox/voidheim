## v14 N1: the controls page, built headless (as every check builds it), asks no display for a keyboard
## layout, and a wreck going frees no material its meshes still wear: those printed "Not supported by this
## display server" 31 times and "Parameter material is null" 6 times in every check's log.
extends RefCounted


class Count extends Logger:
	var n := 0
	var materials := 0
	var _lock := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		_lock.lock()
		if "Not supported by this display server" in code + rationale:
			n += 1
		if "\"material\" is null" in code + rationale:
			materials += 1
		_lock.unlock()


func run(main: Node) -> String:
	var tree := main.get_tree()
	var count := Count.new()
	OS.add_logger(count)
	var panel: Node = load("res://game/ui/keybind_panel.gd").new()
	main.add_child(panel)
	await tree.process_frame
	panel.call("_refresh")
	Controls.rows()
	panel.queue_free()
	# One of the world's wrecks (they printed it as the game closed).
	var wrecks := main.get_children().filter(func(c: Node) -> bool: return c is Wreck)
	if wrecks.is_empty():
		OS.remove_logger(count)
		return "no wreck in the world to see go"
	var wreck: Wreck = wrecks[0]
	wreck.free()
	await tree.process_frame
	OS.remove_logger(count)
	if count.n > 0:
		return "the controls page asked the display for key names %d times" % count.n
	if count.materials > 0:
		return "a wreck going printed 'material is null' %d times" % count.materials
	return ""
