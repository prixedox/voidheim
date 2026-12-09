## v14 Z1: the world map round the start, where the Holder vault, signal beacons, cave mouths and the boss
## lie close: no label is written over another, and you and the boss keep theirs.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	# Explored out to the canyons and the boss, as the map shot has it.
	Shots.pose(main, "map")
	var map: WorldMap = main.get("world_map")
	await tree.process_frame
	if not map.visible:
		return "the map didn't open"
	var font := ThemeDB.fallback_font
	var markers: Array = map.get("_markers")
	var places: Array = map.label_places(font)
	var boxes: Array[Rect2] = []
	var shown := {}
	for i in markers.size():
		if places[i] == null:
			continue
		var text := str(markers[i].label)
		var box := MapLabels.rect(places[i], font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, WorldMap.LABEL_SIZE))
		for b: Rect2 in boxes:
			if b.intersects(box):
				return "\"%s\" is written over another label" % text
		boxes.append(box)
		shown[text] = true
	if not shown.has("You"):
		return "your own label was left off"
	if not shown.keys().any(func(t: String) -> bool: return t.begins_with("Rift Queen")):
		return "the boss's label was left off"
	map.close()
	return ""
