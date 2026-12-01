## Player settings, kept apart from any world: graphics quality, the window, the mouse, the view and the
## volume. The file is user data: unknown or bad values are reported and replaced by the default for that
## one setting, and settings missing from an older file take their defaults. Pure.
class_name VoidSettings
extends RefCounted

const DEFAULTS := {"quality": "medium", "sensitivity": 1.0, "volume": 0.8, "music": 0.7, "sfx": 1.0, "ui": 1.0,
	"tutorial": true, "fullscreen": false, "resolution": "1280x720", "invert_y": false, "fov": 70.0,
	"captions": false, "palette": "normal", "ui_scale": 1.0, "toggle_sprint": false, "toggle_block": false,
	"camera_shake": true, "flashes": true, "head_bob": true, "name": "Pilot", "color": 0}
## The volumes besides the master one, each 0 to 1 on its own bus (v12 audio).
const VOLUMES := ["music", "sfx", "ui"]
const SENSITIVITY_RANGE := Vector2(0.2, 3.0)
## Field of view on foot, in degrees (the engine's camera is built for 70).
const FOV_RANGE := Vector2(55.0, 100.0)
## Window sizes offered when not fullscreen.
## UI scale (v12 T3), applied as the window's content scale.
const UI_SCALE_RANGE := Vector2(0.75, 1.5)
const RESOLUTIONS := ["1280x720", "1366x768", "1600x900", "1920x1080", "2560x1440"]


## Reads "key=value" lines (a bare preset name from older versions means the quality).
## Returns {settings, errors: PackedStringArray}.
static func parse(text: String) -> Dictionary:
	var out := DEFAULTS.duplicate()
	var errors := PackedStringArray()
	for raw in text.split("\n", false):
		var line := raw.strip_edges()
		if line == "":
			continue
		if not line.contains("="):
			line = "quality=" + line
		var key := line.get_slice("=", 0).strip_edges()
		var value := line.get_slice("=", 1).strip_edges()
		match key:
			"quality":
				if Scenery.NAMES.has(value):
					out.quality = value
				else:
					errors.append("unknown graphics quality '%s'; using %s" % [value, DEFAULTS.quality])
			"sensitivity":
				if value.is_valid_float() and float(value) >= SENSITIVITY_RANGE.x and float(value) <= SENSITIVITY_RANGE.y:
					out.sensitivity = float(value)
				else:
					errors.append("mouse sensitivity '%s' must be %s to %s; using %s" % [value, SENSITIVITY_RANGE.x, SENSITIVITY_RANGE.y, DEFAULTS.sensitivity])
			"volume":
				if value.is_valid_float() and float(value) >= 0.0 and float(value) <= 1.0:
					out.volume = float(value)
				else:
					errors.append("volume '%s' must be 0 to 1; using %s" % [value, DEFAULTS.volume])
			"music", "sfx", "ui":
				if value.is_valid_float() and float(value) >= 0.0 and float(value) <= 1.0:
					out[key] = float(value)
				else:
					errors.append("%s volume '%s' must be 0 to 1; using %s" % [key, value, DEFAULTS[key]])
			# v12 T1: whether the first hour's tutorial cards show (Tutorial).
			# v12 T3: accessibility switches.
			"tutorial", "fullscreen", "invert_y", "captions", "toggle_sprint", "toggle_block", "camera_shake", "flashes", "head_bob":
				if value == "true" or value == "false":
					out[key] = value == "true"
				else:
					errors.append("%s '%s' must be true or false; using %s" % [key, value, DEFAULTS[key]])
			"resolution":
				if RESOLUTIONS.has(value):
					out.resolution = value
				else:
					errors.append("unknown resolution '%s'; using %s" % [value, DEFAULTS.resolution])
			"fov":
				if value.is_valid_float() and float(value) >= FOV_RANGE.x and float(value) <= FOV_RANGE.y:
					out.fov = float(value)
				else:
					errors.append("field of view '%s' must be %s to %s; using %s" % [value, FOV_RANGE.x, FOV_RANGE.y, DEFAULTS.fov])
			"palette":
				if Access.PALETTES.has(value):
					out.palette = value
				else:
					errors.append("unknown palette '%s'; using %s" % [value, DEFAULTS.palette])
			"ui_scale":
				if value.is_valid_float() and float(value) >= UI_SCALE_RANGE.x and float(value) <= UI_SCALE_RANGE.y:
					out.ui_scale = float(value)
				else:
					errors.append("UI scale '%s' must be %s to %s; using %s" % [value, UI_SCALE_RANGE.x, UI_SCALE_RANGE.y, DEFAULTS.ui_scale])
			# v12 T5: the name and suit colour others see in co-op (the host checks the name again).
			"name":
				if Lobby.valid_name(value):
					out.name = value
				else:
					errors.append("player name '%s' isn't usable; using %s" % [value, DEFAULTS.name])
			"color":
				if value.is_valid_int() and Lobby.valid_color(int(value)):
					out.color = int(value)
				else:
					errors.append("suit colour '%s' must be 0 to %d; using %s" % [value, Lobby.COLORS.size() - 1, DEFAULTS.color])
			_:
				errors.append("unknown setting '%s' ignored" % key)
	return {"settings": out, "errors": errors}


static func format(s: Dictionary) -> String:
	var out := ""
	for key: String in DEFAULTS:
		out += "%s=%s\n" % [key, str(s.get(key, DEFAULTS[key])).to_lower() if typeof(DEFAULTS[key]) == TYPE_BOOL else s.get(key, DEFAULTS[key])]
	return out


## "1600x900" as a size.
static func size_of(resolution: String) -> Vector2i:
	return Vector2i(int(resolution.get_slice("x", 0)), int(resolution.get_slice("x", 1)))


## Rebound keys, one "action=event" line each, the event "key:<physical keycode>" or "mouse:<button>".
## Only actions in `known` are kept. Returns {binds: {action: [event text]}, errors}.
static func parse_binds(text: String, known: Array) -> Dictionary:
	var binds := {}
	var errors := PackedStringArray()
	for raw in text.split("\n", false):
		var line := raw.strip_edges()
		if line == "" or not line.contains("="):
			continue
		var action := line.get_slice("=", 0).strip_edges()
		var ev := line.get_slice("=", 1).strip_edges()
		if not known.has(action):
			errors.append("unknown action '%s' ignored" % action)
			continue
		var kind := ev.get_slice(":", 0)
		var code := ev.get_slice(":", 1)
		if (kind != "key" and kind != "mouse") or not code.is_valid_int() or int(code) <= 0:
			errors.append("binding '%s' for %s is not a key or mouse button" % [ev, action])
			continue
		if not binds.has(action):
			binds[action] = []
		binds[action].append(ev)
	return {"binds": binds, "errors": errors}


static func format_binds(binds: Dictionary) -> String:
	var out := ""
	for action: String in binds:
		for ev: String in binds[action]:
			out += "%s=%s\n" % [action, ev]
	return out
