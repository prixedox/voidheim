## Fabricator extensions in the real game: a level-2 recipe can't be made at a bare fabricator; placing a
## tool rack beside it opens it.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.inventory = Inventory.merge(player.inventory, {"stone": 8, "iron_ore": 3, "copper_ingot": 6, "iron_ingot": 6, "plate": 6, "wire": 4})
	main.call("_on_craft", "fabricator_kit")
	main.call("_on_place", "fabricator_kit")
	await tree.process_frame
	main.call("_on_craft", "copper_mace")
	if Inventory.count(player.inventory, "copper_mace") > 0:
		return "made a level-2 mace at a bare fabricator"
	main.call("_on_craft", "tool_rack_kit")
	if Inventory.count(player.inventory, "tool_rack_kit") != 1:
		return "couldn't make a tool rack kit: %s" % [player.inventory]
	player.view_yaw += 1.2
	main.call("_on_place", "tool_rack_kit")
	await tree.process_frame
	if Recipes.level(main.call("stations_near", player.global_position)) != 2:
		return "the fabricator is level %d with a tool rack beside it" % Recipes.level(main.call("stations_near", player.global_position))
	main.call("_on_craft", "copper_mace")
	if Inventory.count(player.inventory, "copper_mace") != 1:
		return "the tool rack didn't open the mace: %s" % [player.inventory]
	return ""
