## Player settings, kept apart from any world: graphics quality and mouse sensitivity. The file is user
## data: unknown or bad values are reported and replaced by the default for that one setting. Pure.
class_name VoidSettings
extends RefCounted

const DEFAULTS := {"quality": "medium", "sensitivity": 1.0, "volume": 0.8, "music": 0.7, "sfx": 1.0, "ui": 1.0, "tutorial": true}
## The volumes besides the master one, each 0 to 1 on its own bus (v12 audio).
const VOLUMES := ["music", "sfx", "ui"]
const SENSITIVITY_RANGE := Vector2(0.2, 3.0)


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
			"tutorial":
				if value in ["true", "false"]:
					out.tutorial = value == "true"
				else:
					errors.append("tutorial '%s' must be true or false; using %s" % [value, DEFAULTS.tutorial])
			_:
				errors.append("unknown setting '%s' ignored" % key)
	return {"settings": out, "errors": errors}


static func format(s: Dictionary) -> String:
	var out := "quality=%s\nsensitivity=%s\nvolume=%s\n" % [s.quality, s.sensitivity, s.volume]
	for key: String in VOLUMES:
		out += "%s=%s\n" % [key, s.get(key, DEFAULTS[key])]
	out += "tutorial=%s\n" % ("true" if s.get("tutorial", true) else "false")
	return out
