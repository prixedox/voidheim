## The world save: what is written to disk and read back. The file is user data, so reading treats it as
## untrusted: anything missing, mistyped or out of range is an error, never a silent default.
class_name SaveData
extends RefCounted

const VERSION := 1

var world_seed := 0
var player_position := Vector3.ZERO
var view_yaw := 0.0
## Seconds since the first dawn.
var time := 0.0


func to_json() -> String:
	return JSON.stringify({
		"version": VERSION,
		"seed": world_seed,
		"player": [player_position.x, player_position.y, player_position.z],
		"view_yaw": view_yaw,
		"time": time,
	}, "\t")


## Reads a save; on a bad file returns the error text in `error` and null in `data`.
static func parse(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"data": null, "error": "save is not valid JSON (line %d: %s)" % [json.get_error_line(), json.get_error_message()]}
	var root: Variant = json.data
	if typeof(root) != TYPE_DICTIONARY:
		return {"data": null, "error": "save is not a JSON object"}
	var d := root as Dictionary
	if d.get("version") != float(VERSION):
		return {"data": null, "error": "save version %s is not %d" % [d.get("version"), VERSION]}
	var s := SaveData.new()
	var seed_value: Variant = d.get("seed")
	if typeof(seed_value) != TYPE_FLOAT or float(seed_value) != floorf(float(seed_value)):
		return {"data": null, "error": "save seed must be a whole number, got %s" % [seed_value]}
	s.world_seed = int(seed_value)
	var p: Variant = d.get("player")
	if typeof(p) != TYPE_ARRAY or (p as Array).size() != 3 or (p as Array).any(func(v: Variant) -> bool: return typeof(v) != TYPE_FLOAT or not is_finite(float(v))):
		return {"data": null, "error": "save player position must be three finite numbers, got %s" % [p]}
	var pa := p as Array
	s.player_position = Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
	if s.player_position.length() > 100000.0:
		return {"data": null, "error": "save player position %s is off the map" % [s.player_position]}
	for key: String in ["view_yaw", "time"]:
		var v: Variant = d.get(key)
		if typeof(v) != TYPE_FLOAT or not is_finite(float(v)):
			return {"data": null, "error": "save %s must be a finite number, got %s" % [key, v]}
	s.view_yaw = float(d.view_yaw)
	s.time = float(d.time)
	if s.time < 0.0:
		return {"data": null, "error": "save time %s is negative" % [s.time]}
	return {"data": s, "error": ""}
