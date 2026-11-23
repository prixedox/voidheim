## Blueprints in the real game: a belt line running into a chest is copied, turned a quarter, and laid down
## whole elsewhere, paid at once; the copy runs like the original, and a spot already built is refused.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var base: Base = main.get("base")
	var factory: Factory = main.get("factory")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var spot := Vector3(-30, 0, 30)
	player.global_position = Vector3(spot.x, gen.height(spot.x, spot.z) + 0.3, spot.z)
	for f in 240:
		await tree.process_frame
	player.inventory = {"stone": 200, "iron_ore": 20, "iron_ingot": 20, "copper_ingot": 5, "plate": 40}
	main.call("_on_craft", "fabricator_kit")
	player.view_yaw = PI
	main.call("_on_place", "fabricator_kit")
	main.set("build_mode", true)
	var at := VoidBuild.cell_of(player.global_position) + Vector2i(1, -2)
	for i in 3:
		var key := "fac:%d:%d" % [at.x + i, at.y]
		var kind := "chest" if i == 2 else "belt"
		main.call("do_op", {"op": "place", "key": key, "kind": kind, "y": base.level_for(key, main.call("_cell_ground", key)), "extra": {"dir": 1}})
	await tree.process_frame
	if not main.call("copy_blueprint", at, at + Vector2i(2, 0)):
		return "couldn't copy the belt line"
	main.set("_bp_turns", 1)
	var origin := at + Vector2i(-2, 2)
	var plates := Inventory.count(player.inventory, "plate")
	if not main.call("place_blueprint", origin):
		return "couldn't place the copied line"
	await tree.process_frame
	# Turned a quarter clockwise about its corner: the east-running row now runs south down column -1.
	for z in 3:
		var key := "fac:%d:%d" % [origin.x - 1, origin.y + z]
		if not base.pieces.has(key):
			return "no copied piece at %s; pieces %s" % [key, base.pieces.keys()]
		if int(base.pieces[key].get("dir", -1)) != 2:
			return "the copy at %s faces %s, not south" % [key, base.pieces[key].get("dir")]
	if not factory.belts.has(Vector2i(origin.x - 1, origin.y)) or not factory.machines.has(Vector2i(origin.x - 1, origin.y + 2)):
		return "the copied line isn't running in the factory"
	var cost := Blueprint.cost(Blueprint.copy(base.pieces, at, at + Vector2i(2, 0)))
	if Inventory.count(player.inventory, "plate") != plates - int(cost.get("plate", 0)):
		return "the copy cost %d plate, not %d" % [plates - Inventory.count(player.inventory, "plate"), cost.get("plate", 0)]
	if main.call("place_blueprint", origin):
		return "placed a copy over pieces already built"
	return ""
