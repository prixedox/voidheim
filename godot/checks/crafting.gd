## The first tier, in the real game: make and place a fabricator and a smelter, smelt ore, make parts and
## a plasma drill, and the drill becomes the one in use.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.inventory = {"hand_drill": 1, "stone": 60, "iron_ore": 60, "copper_ore": 20, "silica": 10, "queen_gland": 1}
	main.call("_on_craft", "fabricator_kit")
	main.call("_on_place", "fabricator_kit")
	main.call("_on_craft", "smelter_kit")
	if Inventory.count(player.inventory, "smelter_kit") != 1:
		return "no smelter kit after placing the fabricator: %s, stations near %s" % [player.inventory, main.call("stations_near", player.global_position)]
	# Turn, so the smelter lands beside the fabricator, not on it.
	player.view_yaw += PI / 2
	main.call("_on_place", "smelter_kit")
	var near: Array = main.call("stations_near", player.global_position)
	if not (near.has("fabricator") and near.has("smelter")):
		return "stations near after placing both: %s" % [near]
	# The plasma drill needs the fabricator at level 2: a tool rack beside it.
	var steps: Array[String] = []
	for i in 13:
		steps.append("iron_ingot")
	for i in 5:
		steps.append("copper_ingot")
	steps.append_array(["glass", "wire", "wire", "circuit", "plate", "plate", "plate", "tool_rack_kit", "place", "plasma_drill"])
	for step in steps:
		if step == "place":
			player.view_yaw += PI / 2
			main.call("_on_place", "tool_rack_kit")
			continue
		var before := player.inventory.duplicate()
		main.call("_on_craft", step)
		if player.inventory == before:
			return "could not make %s with %s" % [step, before]
	if Gear.best(player.inventory, "drill") != "plasma_drill":
		return "plasma drill not in use: %s" % [player.inventory]
	return ""
