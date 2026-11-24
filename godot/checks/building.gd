## Building in the real game: placing needs a fabricator near; an aimed floor goes down and comes back
## up with its cost refunded; a closed room with an oxygen generator gives air, and a missing wall loses it.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var base: Base = main.get("base")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var spot := Vector3(-30, 0, 30)
	player.global_position = Vector3(spot.x, gen.height(spot.x, spot.z) + 0.3, spot.z)
	for f in 240:
		await tree.process_frame
	player.inventory = {"hand_drill": 1, "stone": 200, "iron_ore": 20, "iron_ingot": 20, "copper_ingot": 5, "ice": 10}
	main.set("build_mode", true)
	main.set("_build_kind", "floor")
	player.view_yaw = 0.0
	player.view_pitch = -1.0
	# The view settles on physics steps (FollowCamera), which headless drawn frames can outrun.
	for f in 10:
		await tree.physics_frame
	if main.call("place_aimed"):
		return "placed with no fabricator near"
	main.call("_on_craft", "fabricator_kit")
	player.view_yaw = PI
	main.call("_on_place", "fabricator_kit")
	player.view_yaw = 0.0
	for f in 10:
		await tree.physics_frame
	# Step so the aim falls in the middle of a cell, not on a boundary.
	var aim: Dictionary = main.call("_aim_point")
	var mid := VoidBuild.cell_centre(VoidBuild.cell_of(aim.position))
	player.global_position += Vector3(mid.x - aim.position.x, 0, mid.y - aim.position.z)
	for f in 10:
		await tree.physics_frame
	var stone := Inventory.count(player.inventory, "stone")
	if not main.call("place_aimed"):
		return "could not place a floor where aimed, near a fabricator"
	if Inventory.count(player.inventory, "stone") != stone - 4 or base.pieces.size() != 1:
		return "floor cost or count wrong: stone %d, pieces %s" % [Inventory.count(player.inventory, "stone"), base.pieces]
	for f in 5:
		await tree.physics_frame
	if not main.call("remove_aimed"):
		var hit: Variant = main.call("_aim_point")
		return "could not take the floor back up; aim hits %s, pieces %s, camera %s" % [hit, base.pieces, player.camera.global_position]
	if Inventory.count(player.inventory, "stone") != stone or not base.pieces.is_empty():
		return "removal did not refund: stone %d, pieces %s" % [Inventory.count(player.inventory, "stone"), base.pieces]
	# A 2 × 1 room around the player, with an airlock and a generator.
	var c := VoidBuild.cell_of(player.global_position)
	var y := gen.height(player.global_position.x, player.global_position.z)
	for dx in 2:
		base.place("cell:%d:%d" % [c.x + dx, c.y], "floor", y)
		base.place("roof:%d:%d" % [c.x + dx, c.y], "roof", y)
		base.place("h:%d:%d" % [c.x + dx, c.y], "wall", y)
		base.place("h:%d:%d" % [c.x + dx, c.y + 1], "wall", y)
	base.place("v:%d:%d" % [c.x, c.y], "wall", y)
	base.place("v:%d:%d" % [c.x + 2, c.y], "airlock", y)
	var inside := Vector3(VoidBuild.cell_centre(c).x, y + 0.2, VoidBuild.cell_centre(c).y)
	if base.breathable(inside):
		return "room has air with no generator"
	base.place("device:%d:%d" % [c.x + 1, c.y], "o2_generator", y)
	if not base.breathable(inside):
		return "sealed room with a generator has no air: rooms %s" % [base.rooms]
	base.remove("h:%d:%d" % [c.x, c.y])
	if base.breathable(inside):
		return "room kept its air with a wall gone"
	return ""
