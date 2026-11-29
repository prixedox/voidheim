## The new places on the maps in the real game: the system map says each world's boss and signature
## places, and a region feature shows on the world map once its ground has been seen.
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
	sys.close()
	if not ("Rift Queen" in text and "Hulk Core" in text and "Crystal Grotto" in text):
		return "the system map doesn't list bosses and places: %s" % text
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
