## Late consumers in the real game (v11 J10): at a level-3 fabricator the late chain's parts make the
## tier-6 gear and a rebreather; the composite drill is held with its model, the shield strapped, the suit
## worn and the rebreather fitted; and a ship of the six late blocks stands with every block drawn.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.inventory = {"hand_drill": 1, "fabricator_kit": 1, "tool_rack_kit": 1, "lathe_kit": 1}
	for kit: String in ["fabricator_kit", "tool_rack_kit", "lathe_kit"]:
		main.call("_on_place", kit)
		player.view_yaw += PI / 2
	if Recipes.level(main.call("stations_near", player.global_position)) < 3:
		return "fabricator below level 3: %s" % [main.call("stations_near", player.global_position)]
	player.inventory = {"hand_drill": 1, "composite_plate": 6, "servo": 2, "supercomputer": 1, "titanium_alloy": 8,
		"carbon_fibre": 12, "insulated_cable": 5, "cooling_system": 1, "ballistic_plate": 3, "polymer": 6,
		"plasma_lens": 1, "capacitor": 3, "board": 2, "cobalt_steel": 1, "sensor": 1}
	# v11 Length: tier-6 gear opens at milestone 12, Composite Arms; locked below it.
	main.save.milestone = Milestones.recipe_tier_of("composite_drill") - 1
	var locked := player.inventory.duplicate()
	main.call("_on_craft", "composite_drill")
	if Inventory.count(player.inventory, "composite_drill") != Inventory.count(locked, "composite_drill"):
		return "the composite drill was made before its milestone"
	main.save.milestone = Milestones.TIERS.size()
	for id: String in ["composite_drill", "composite_suit", "composite_shield", "plasma_caster", "shock_bolt", "rebreather"]:
		var before := player.inventory.duplicate()
		main.call("_on_craft", id)
		if Inventory.count(player.inventory, id) == Inventory.count(before, id):
			return "could not make %s with %s" % [id, before]
	main.call("_on_fit", "rebreather")
	for i in 10:
		await tree.physics_frame
	if Gear.best(player.inventory, "drill") != "composite_drill" or player.get("_drill") != "composite_drill" or player.get("_drill_model") == null:
		return "the composite drill isn't held: %s" % player.get("_drill")
	if player.rig.shield_shown() != "composite_shield" or player.rig.suit_shown() != "composite_suit":
		return "shield %s, suit %s" % [player.rig.shield_shown(), player.rig.suit_shown()]
	if player.module != "rebreather" or player.vitals.module_scale >= Modules.air("air_recycler"):
		return "rebreather not fitted: %s, scale %s" % [player.module, player.vitals.module_scale]
	# A ship of the late blocks: every block drawn, the plasma thruster with its flame.
	var sb := ShipBody.new()
	sb.position = Vector3(60, gen.height(60, 40) + 2.0, 40)
	var kinds := ["cockpit", "composite_armor", "plasma_thruster", "servo_gyro", "supercapacitor", "fusion_reactor", "reinforced_cargo"]
	for i in kinds.size():
		sb.ship.add(Vector3i(i % 4, 0, i / 4), kinds[i], 3)
	main.call("_add_ship", sb)
	await tree.physics_frame
	var looks: Dictionary = sb.get("_looks")
	if looks.size() != kinds.size():
		return "the ship drew %d of %d blocks" % [looks.size(), kinds.size()]
	if (sb.get("_flames") as Array).size() != 1:
		return "the plasma thruster has no flame"
	if sb.ship.hold_capacity() != int(Ship.BLOCKS.reinforced_cargo.cargo):
		return "the reinforced cargo holds %d" % sb.ship.hold_capacity()
	return ""
