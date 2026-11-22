## Hit weight in the real game: a landed swing freezes the world for a moment and shoves the crawler away
## from the pilot.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.global_position = Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	await tree.create_timer(0.5).timeout
	player.inventory = {"hand_drill": 1, "iron_blade": 1}
	player.view_yaw = 0.0
	var crawler: Creature = main.call("spawn_creature", "crawler", player.global_position + Vector3(0, 0, -1.8))
	crawler.process_mode = Node.PROCESS_MODE_DISABLED
	await tree.physics_frame
	crawler.process_mode = Node.PROCESS_MODE_INHERIT
	main.call("_on_swung", player.camera.global_position, -player.camera.global_basis.z, false)
	var knock: Vector3 = crawler.get("_knock")
	if knock.z > -1.0:
		return "the crawler wasn't shoved away from the pilot: knock %s" % knock
	if Engine.time_scale >= 1.0:
		return "a landed blow didn't freeze the world (time scale %s)" % Engine.time_scale
	await tree.create_timer(0.3, true, false, true).timeout
	if Engine.time_scale != 1.0:
		return "the freeze didn't end (time scale %s)" % Engine.time_scale
	return ""
