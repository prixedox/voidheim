## Gear upgrades in the real game: at a fabricator, the craft panel's upgrade raises the drill a level
## for its cost, and the upgraded drill breaks rock harder.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.inventory = Inventory.merge(player.inventory, {"stone": 8, "iron_ore": 3, "circuit": 1})
	main.call("_on_upgrade", "hand_drill")
	if Gear.level(player.levels, "hand_drill") != 1:
		return "upgraded with no fabricator near"
	main.call("_on_craft", "fabricator_kit")
	main.call("_on_place", "fabricator_kit")
	await tree.process_frame
	main.call("_on_upgrade", "hand_drill")
	if Gear.level(player.levels, "hand_drill") != 1:
		return "upgraded without the materials"
	player.inventory = Inventory.merge(player.inventory, {"iron_ingot": 2})
	var before := Inventory.count(player.inventory, "iron_ingot")
	main.call("_on_upgrade", "hand_drill")
	if Gear.level(player.levels, "hand_drill") != 2:
		return "the upgrade did nothing: levels %s, pack %s" % [player.levels, player.inventory]
	if before - Inventory.count(player.inventory, "iron_ingot") != int(Gear.upgrade_cost("hand_drill", 2).iron_ingot):
		return "the upgrade took the wrong cost"
	if Gear.damage(player.levels, "hand_drill") <= float(Gear.DEFS.hand_drill.damage):
		return "the level 2 drill hits no harder"
	# The level goes with the save.
	main.call("_gather_save")
	if (main.get("save") as SaveData).levels != {"hand_drill": 2}:
		return "the save holds levels %s" % [(main.get("save") as SaveData).levels]
	return ""
