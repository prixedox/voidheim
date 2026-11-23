## The pilot standing across the steepest ground near the start keeps both soles on it, through the shared
## engine's foot planting (BodyMesh.ground_mask): neither foot floats over the slope nor sinks into it.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var spot: Vector2 = load("res://checks/creature_feet.gd").steepest(gen, Vector2(60, 0), 40.0)
	player.global_position = Vector3(spot.x, gen.height(spot.x, spot.y) + 0.3, spot.y)
	# Standing across the slope, uphill to the right, so one foot sits well above the other.
	var uphill := Vector2(gen.height(spot.x + 1.0, spot.y) - gen.height(spot.x - 1.0, spot.y), gen.height(spot.x, spot.y + 1.0) - gen.height(spot.x, spot.y - 1.0))
	player.set("_facing", atan2(-uphill.y, uphill.x))
	await tree.create_timer(1.5).timeout
	var mesh: BodyMesh = player.rig.find_children("*", "BodyMesh", false, false)[0]
	var gaps: Array[float] = []
	for bone: String in ["L_Foot", "R_Foot"]:
		var ankle := mesh.skeleton.global_transform * mesh.skeleton.get_bone_global_pose(mesh.skeleton.find_bone(bone)).origin
		gaps.append(ankle.y - gen.height(ankle.x, ankle.z) - BodyParts.ANKLE_HEIGHT)
	for gap in gaps:
		if absf(gap) > 0.03:
			return "on a slope an ankle is %.2f m off its height over the ground (%s)" % [gap, gaps]
	return ""
