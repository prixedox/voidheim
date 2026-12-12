## The new places on the maps in the real game: the system map says each world's boss, signature places
## and suit danger, and a region feature shows on the world map once its ground has been seen.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var sys: SystemMap = main.get("system_map")
	sys.open("outhold", 0.0)
	var text := ""
	for l: Label in sys.find_children("*", "Label", true, false):
		text += l.text + "\n"
	# The map fits the game's 720-high screen, the longer list scrolling inside it (with each world's suit
	# danger the station's row ran off the bottom). Headless, the window is taller: measure what it needs.
	await tree.process_frame
	var panel := sys.get_child(0) as Control
	var high := float(ProjectSettings.get_setting("display/window/size/viewport_height"))
	if panel.get_combined_minimum_size().y > high - 40.0:
		sys.close()
		return "the system map needs %.0f px, more than a %.0f-high screen" % [panel.get_combined_minimum_size().y, high]
	sys.close()
	if not ("Rift Queen" in text and "Hulk Core" in text and "Crystal Grotto" in text):
		return "the system map doesn't list bosses and places: %s" % text
	# v14 PT15: and each world's suit danger, before you fly: Cinder's sun, the Belt's cold.
	if not ("the sun drains COOL by day" in text and "the dark drains HEAT day and night" in text and "Spore Filter" in text):
		return "the system map doesn't say each world's suit danger: %s" % text
	var f: Dictionary = RegionFeatures.of(gen)[0]
	var label: String = RegionFeatures.KINDS[f.kind].name
	var before: Array = main.call("_map_markers")
	if before.any(func(m: Dictionary) -> bool: return m.at == Vector2(f.x, f.z)):
		return "an unseen %s is already on the map" % label
	Explore.reveal(main.get("explored"), f.x, f.z, 50.0)
	var after: Array = main.call("_map_markers")
	if not after.any(func(m: Dictionary) -> bool: return m.at == Vector2(f.x, f.z) and m.label == label):
		return "a seen %s isn't on the map" % label
	return ""
