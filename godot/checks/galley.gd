## Cooking in the real game: a galley kit made at a fabricator and placed; a crop meal can't be cooked
## away from it and can beside it; eating it adds to max health.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.inventory = Inventory.merge(player.inventory, {"stone": 8, "iron_ore": 3, "plate": 6, "iron_ingot": 4, "copper_ingot": 2, "glass": 2, "frost_bean": 6, "crawler_meat": 2, "ice": 1})
	main.call("_on_craft", "bean_stew")
	if Inventory.count(player.inventory, "bean_stew") > 0:
		return "cooked with no galley"
	main.call("_on_craft", "fabricator_kit")
	main.call("_on_place", "fabricator_kit")
	await tree.process_frame
	main.call("_on_craft", "galley_kit")
	player.view_yaw += 1.4
	main.call("_on_place", "galley_kit")
	await tree.process_frame
	main.call("_on_craft", "bean_stew")
	if Inventory.count(player.inventory, "bean_stew") != 1:
		return "couldn't cook at the galley: %s near %s" % [player.inventory, main.call("stations_near", player.global_position)]
	var before := player.vitals.max_health
	player.meals = Food.eat(player.meals, "bean_stew")
	await tree.physics_frame
	await tree.physics_frame
	if player.vitals.max_health <= before:
		return "bean stew added no health: %s to %s" % [before, player.vitals.max_health]
	return ""
