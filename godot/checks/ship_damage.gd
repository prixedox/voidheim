## Ship damage in the real game: the drill grinds a block back into its parts; breaking the block that
## joins two halves leaves two ships; a ship dropped from height breaks where it lands.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	# A bar of five armour blocks lying on the ground beside you.
	var at := player.global_position + Vector3(0, 0, -6)
	var bar := ShipBody.new()
	bar.position = Vector3(at.x, gen.height(at.x, at.z) + 2.0, at.z)
	for x in range(-2, 3):
		bar.ship.add(Vector3i(x, 0, 0), "armor")
	main.call("_add_ship", bar)
	await tree.create_timer(2.0).timeout
	var ships: Array = main.get("ships")
	var plates := Inventory.count(player.inventory, "plate")
	# Grind the middle block with swings, aimed at it.
	var target := bar.to_global(Vector3.ZERO)
	player.global_position = Vector3(target.x, gen.height(target.x, target.z + 3.0) + 0.3, target.z + 3.0)
	player.view_yaw = 0.0
	for f in 10:
		await tree.physics_frame
	var to := target - player.camera.global_position
	player.view_pitch = -atan2(-to.y, Vector2(to.x, to.z).length())
	for f in 5:
		await tree.physics_frame
	var swings := 0
	while bar.ship.blocks.has(Vector3i.ZERO) and swings < 12:
		player.vitals.stamina = 100.0
		player.call("_try_swing")
		swings += 1
		await tree.create_timer(0.8).timeout
	if bar.ship.blocks.has(Vector3i.ZERO):
		return "middle block not ground away after %d swings" % swings
	if Inventory.count(player.inventory, "plate") < plates + 6:
		return "grinding gave back %s" % [player.inventory]
	await tree.process_frame
	if ships.size() != 2:
		return "breaking the middle left %d ships, not 2" % ships.size()
	# Drop a block from 60 m.
	var faller := ShipBody.new()
	var fx := player.global_position + Vector3(10, 0, 0)
	faller.position = Vector3(fx.x, gen.height(fx.x, fx.z) + 60.0, fx.z)
	for y in 3:
		faller.ship.add(Vector3i(0, y, 0), "cockpit" if y == 2 else "ion_thruster" if y == 0 else "armor", 3)
	main.call("_add_ship", faller)
	await tree.create_timer(8.0).timeout
	if is_instance_valid(faller) and faller.ship.blocks.size() == 3 and faller.wear.is_empty():
		return "a 60 m fall did no damage (speed at the end %s)" % faller.linear_velocity
	# What's left of a worn ship keeps its damage in the save.
	var worn: ShipBody = ships[0]
	var cell: Vector3i = worn.ship.blocks.keys()[0]
	worn.damage(cell, 5.0)
	var meshes := ((worn.get("_looks") as Dictionary)[cell] as Node).find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty() or (meshes[0] as MeshInstance3D).material_overlay == null:
		return "a worn block shows no scorch"
	main.call("_gather_save")
	var back: SaveData = SaveData.parse((main.get("save") as SaveData).to_json()).data
	var kept := back.ships.any(func(sh: Dictionary) -> bool: return not (sh.wear as Array).is_empty())
	if not kept:
		return "block damage was not saved: %s" % [worn.wear]
	return ""
