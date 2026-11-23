## Cold in the real game: a night outside drains the suit's heat and, empty, hurts; a heater close by
## fills it again; a warmed planet's night doesn't chill.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var sky: SkyCycle = main.get("sky")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var spot := Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	player.global_position = spot
	# Midnight, on a dead moon.
	sky.time = SkyCycle.DAY_SECONDS * 2.0
	main.set("planet", {"heat": 0.0, "pressure": 0.0, "oxygen": 0.0, "biomass": 0.0})
	await tree.create_timer(0.3).timeout
	if player.warm or player.chill <= 0.0:
		return "midnight outside isn't cold (chill %s, warm %s)" % [player.chill, player.warm]
	var before := player.vitals.heat
	await tree.create_timer(1.0).timeout
	if player.vitals.heat >= before:
		return "the night didn't drain the suit's heat (%.1f -> %.1f)" % [before, player.vitals.heat]
	player.vitals.heat = 0.0
	player.vitals.health = 100.0
	player.vitals.oxygen = 100.0
	await tree.create_timer(1.0).timeout
	if player.vitals.health >= 100.0:
		return "an empty heat reserve didn't hurt"
	# A heater beside you warms you back up.
	player.inventory = {"iron_ingot": 10, "copper_ingot": 10, "stone": 30}
	var key := VoidBuild.key_at("heater", spot + Vector3(3, 0, 0))
	main.call("do_op", {"op": "place", "key": key, "kind": "heater", "y": gen.height(spot.x + 3.0, spot.z), "extra": {}})
	main.set("_compass_left", 0.0)
	await tree.create_timer(1.0).timeout
	if not player.warm or player.vitals.heat <= 0.0:
		return "a heater 3 m off didn't warm the suit (warm %s, heat %.1f, heaters %s)" % [player.warm, player.vitals.heat, main.get("_heaters")]
	# Thawed, the night no longer bites.
	main.set("planet", {"heat": Cold.ENDS_AT_HEAT, "pressure": 0.0, "oxygen": 0.0, "biomass": 0.0})
	await tree.process_frame
	await tree.process_frame
	if player.chill != 0.0:
		return "a thawed planet's night still chills (%s)" % player.chill
	return ""
