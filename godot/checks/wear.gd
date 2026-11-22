## Gear wear in the real game: a landed blow wears the blade, a worn blade hits softer, and a fabricator
## makes it whole for part of its cost.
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
	player.inventory = {"hand_drill": 1, "iron_blade": 1, "stone": 20, "iron_ore": 10, "iron_ingot": 4}
	player.condition = {}
	player.view_yaw = 0.0
	var whole := await _blow(main, player, tree)
	if Gear.condition(player.condition, "iron_blade") >= 1.0:
		return "a landed blow didn't wear the blade: %s" % [player.condition]
	player.condition = {"iron_blade": Gear.WORN + 0.001}
	await _blow(main, player, tree)
	if not Gear.is_worn(player.condition, "iron_blade"):
		return "the blade didn't turn worn: %s" % [player.condition]
	var worn := await _blow(main, player, tree)
	if not is_equal_approx(worn, whole * Gear.WORN_HIT):
		return "a worn blade took %.1f where a whole one took %.1f" % [worn, whole]
	main.call("_on_repair", "iron_blade")
	if not Gear.is_worn(player.condition, "iron_blade"):
		return "repaired with no fabricator near: %s, near %s" % [player.condition, main.call("stations_near", player.global_position)]
	main.call("_on_craft", "fabricator_kit")
	main.call("_on_place", "fabricator_kit")
	var before := player.inventory.duplicate()
	main.call("_on_repair", "iron_blade")
	if Gear.condition(player.condition, "iron_blade") != 1.0:
		return "the fabricator didn't repair the blade: %s, near %s" % [player.condition, main.call("stations_near", player.global_position)]
	if Inventory.count(player.inventory, "iron_ingot") != Inventory.count(before, "iron_ingot") - 2:
		return "the repair cost %s, pack went %s -> %s" % [Gear.repair_cost("iron_blade"), before, player.inventory]
	return ""


## The damage one swing does to a fresh crawler in front of the pilot.
func _blow(main: Node, player: VoidPlayer, tree: SceneTree) -> float:
	var crawler: Creature = main.call("spawn_creature", "crawler", player.global_position + Vector3(0, 0, -1.8))
	crawler.process_mode = Node.PROCESS_MODE_DISABLED
	await tree.physics_frame
	crawler.process_mode = Node.PROCESS_MODE_INHERIT
	var hp := crawler.hp
	main.call("_on_swung", player.camera.global_position, -player.camera.global_basis.z, false)
	var dealt := hp - crawler.hp
	crawler.queue_free()
	await tree.create_timer(0.3, true, false, true).timeout
	return dealt
