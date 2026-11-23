## Chests as the base's store, in the real game: an aimed floor and a crafted recipe take what the pack
## lacks from the nearest chests; what nobody holds is refused and nothing moves; E on a chest unloads the
## pack into it, keeping gear and meals.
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
	player.inventory = {"hand_drill": 1, "stone": 8, "iron_ore": 3}
	main.call("_on_craft", "fabricator_kit")
	player.view_yaw = PI
	main.call("_on_place", "fabricator_kit")
	player.view_yaw = 0.0
	player.view_pitch = -1.0
	# Two chests behind the player (the aim looks ahead): the near one is drawn from first.
	var c := VoidBuild.cell_of(player.global_position)
	var near := Vector2i(c.x, c.y + 3)
	var far := Vector2i(c.x + 4, c.y + 5)
	for cell: Vector2i in [near, far]:
		var key := "fac:%d:%d" % [cell.x, cell.y]
		base.place(key, "chest", base.level_for(key, main.call("_cell_ground", key)), {"dir": 0})
		main.call("_factory_add", key, base.pieces[key])
	factory.machines[near].input = {"stone": 1, "copper_ingot": 2}
	factory.machines[far].input = {"stone": 10}
	player.inventory = {"hand_drill": 1, "stone": 2}
	main.set("build_mode", true)
	main.set("_build_kind", "floor")
	for f in 10:
		await tree.process_frame
	var aim: Dictionary = main.call("_aim_point")
	var mid := VoidBuild.cell_centre(VoidBuild.cell_of(aim.position))
	player.global_position += Vector3(mid.x - aim.position.x, 0, mid.y - aim.position.z)
	for f in 10:
		await tree.physics_frame
	main.call("place_aimed")
	if not base.pieces.values().any(func(p: Dictionary) -> bool: return p.kind == "floor"):
		return "no floor from 2 stone in the pack and 11 in chests (pack %s)" % [player.inventory]
	if Inventory.count(player.inventory, "stone") != 0 or factory.machines[near].input.has("stone") or Inventory.count(factory.machines[far].input, "stone") != 9:
		return "the floor's 4 stone came from the wrong places: pack %s, near %s, far %s" % [player.inventory, factory.machines[near].input, factory.machines[far].input]
	main.set("build_mode", false)
	main.call("_on_craft", "wire")
	if Inventory.count(player.inventory, "wire") != 3 or Inventory.count(factory.machines[near].input, "copper_ingot") != 1:
		return "wire from a chest's copper: pack %s, near %s" % [player.inventory, factory.machines[near].input]
	var before: Dictionary = player.inventory.duplicate()
	var held: Dictionary = factory.machines[near].input.duplicate()
	main.call("_on_craft", "plasma_drill")
	if player.inventory != before or factory.machines[near].input != held:
		return "a drill nobody has the parts for moved items: pack %s, near %s" % [player.inventory, factory.machines[near].input]
	player.inventory = Inventory.merge(player.inventory, {"iron_ore": 5, "ration": 1})
	main.call("_use_factory", "fac:%d:%d" % [near.x, near.y])
	var picker: ChoicePanel = main.get("choices")
	if not picker.visible:
		return "using the chest did not open its menu"
	picker.picked.emit("chest:unload")
	picker.close()
	if player.inventory != {"hand_drill": 1, "ration": 1}:
		return "unloading left %s in the pack" % [player.inventory]
	if Inventory.count(factory.machines[near].input, "iron_ore") != 5 or Inventory.count(factory.machines[near].input, "wire") != 3:
		return "unloading put %s in the chest" % [factory.machines[near].input]
	return ""
