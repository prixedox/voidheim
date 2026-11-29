## The new points of interest in the real game: supply drops, survey towers and outposts stand in the
## world, and searching a survey tower puts the land round it on your map.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var field: PointField = main.get("points")
	for kind: String in ["supply_drop", "survey_tower", "outpost"]:
		if not field.points.any(func(p: Dictionary) -> bool: return p.kind == kind):
			return "no %s on this world" % kind
	var tower: Dictionary = field.points.filter(func(p: Dictionary) -> bool: return p.kind == "survey_tower")[0]
	var far := Vector2(tower.x, tower.z) + Vector2(Points.SURVEY_REACH * 0.8, 0)
	var explored: PackedByteArray = main.get("explored")
	if Explore.seen(explored, far.x, far.y):
		return "the land round the tower was already seen"
	player.global_position = Vector3(tower.x + 2.5, gen.height(tower.x + 2.5, tower.z) + 0.5, tower.z)
	for i in 2:
		await tree.process_frame
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	main.call("interact")
	var save: SaveData = main.get("save")
	if not save.looted.has(tower.id):
		return "searching the survey tower did nothing"
	if not Explore.seen(main.get("explored"), far.x, far.y):
		return "the survey tower didn't put the land round it on the map"
	return ""
