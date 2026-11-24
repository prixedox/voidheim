## The controls in the real game: every action the game's code reads (found by reading its scripts) is
## bound, with a key or mouse button and, unless listed keyboard-only, a pad control.
extends RefCounted

const CONTROLS := preload("res://game/controls.gd")


func run(_main: Node) -> String:
	var used := {}
	var pattern := RegEx.create_from_string("(?:is_action(?:_just)?(?:_pressed|_released)?|action_press|action_release)\\(\"([a-z_0-9]+)\"|get_vector\\(([^)]*)\\)")
	for path in _scripts("res://game"):
		for m in pattern.search_all(FileAccess.get_file_as_string(path)):
			if m.get_string(1) != "":
				used[m.get_string(1)] = path
			else:
				for name in m.get_string(2).split(","):
					used[name.strip_edges().trim_prefix("\"").trim_suffix("\"")] = path
	if used.size() < 15:
		return "found only %d actions read in game/: the search is broken" % used.size()
	for action: String in used:
		if action.begins_with("ui_"):
			continue
		if not InputMap.has_action(action):
			return "%s reads action %s, which isn't bound" % [used[action], action]
		var events := InputMap.action_get_events(action)
		if not events.any(func(e: InputEvent) -> bool: return e is InputEventKey or e is InputEventMouseButton):
			return "action %s has no key or mouse button" % action
		if action not in CONTROLS.KEYBOARD_ONLY and not events.any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton or e is InputEventJoypadMotion):
			return "action %s has no pad control" % action
	return ""


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out
