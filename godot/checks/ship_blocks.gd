## The new ship blocks in the real game: a ship of heavy armour, a slope, a window, a light, a solar
## panel, an antenna and a medical bay stands with every block drawn; its light shines; the antenna puts
## it on the map; and a pilot who falls comes round beside the medical bay.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var sb := ShipBody.new()
	var at := Vector3(60, gen.height(60, 40) + 2.0, 40)
	sb.position = at
	var kinds := ["cockpit", "heavy_armor", "armor_slope", "window", "light", "ship_solar", "antenna", "medical_bay"]
	for i in kinds.size():
		sb.ship.add(Vector3i(i % 4, 0, i / 4), kinds[i], 4)
	main.call("_add_ship", sb)
	await tree.physics_frame
	if (sb.get("_looks") as Dictionary).size() != kinds.size():
		return "the ship drew %d of %d blocks" % [(sb.get("_looks") as Dictionary).size(), kinds.size()]
	if sb.find_children("*", "OmniLight3D", true, false).is_empty():
		return "the ship light gives no light"
	var marks: Array = main.call("_map_markers")
	if not marks.any(func(m: Dictionary) -> bool: return m.label == "Ship"):
		return "the antenna didn't put the ship on the map"
	main.set("save:bed", "")
	player.vitals.health = 0.0
	player.hurt_by = "fall"
	player._die()
	await tree.create_timer(3.5).timeout
	if player.dead or player.global_position.distance_to(sb.global_position) > 15.0:
		return "came round %s m from the medical bay (dead %s)" % [player.global_position.distance_to(sb.global_position), player.dead]
	return ""
