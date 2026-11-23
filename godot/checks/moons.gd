## Each moon's own rule in the real game: on Cinder the noon sun drains the suit, a heater doesn't help, a
## cobalt suit holds out far longer, and night restores it; on Rime even the day is cold and the night
## worse than the dead moon's, and a heater does help.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var sky: SkyCycle = main.get("sky")
	var hud: Hud = main.get("hud")
	var save: SaveData = main.get("save")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var spot := Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	player.global_position = spot
	player.inventory = {"iron_ingot": 10, "copper_ingot": 10, "stone": 30}
	main.call("do_op", {"op": "place", "key": VoidBuild.key_at("heater", spot + Vector3(3, 0, 0)), "kind": "heater", "y": gen.height(spot.x + 3.0, spot.z), "extra": {}})
	main.set("_compass_left", 0.0)
	main.set("planet", {"heat": 0.0, "pressure": 0.0, "oxygen": 0.0, "biomass": 0.0})
	sky.time = SkyCycle.DAY_SECONDS * 2.0
	await _frames(tree)
	var dead_moon_night := player.chill
	# Cinder at noon.
	save.body = "cinder"
	sky.time = SkyCycle.DAY_SECONDS * 2.5
	await _frames(tree)
	var gauge: String = (hud.get("_tags").heat as Label).text
	if gauge != "COOL":
		return "Cinder's gauge reads %s" % gauge
	if player.chill <= 0.0 or player.warm:
		return "Cinder's noon beside a heater doesn't strain the suit (chill %s, warm %s)" % [player.chill, player.warm]
	var bare := Cold.seconds_left(Cold.MAX, player.chill, false, player.ease)
	player.inventory["cobalt_suit"] = 1
	await _frames(tree)
	var suited := Cold.seconds_left(Cold.MAX, player.chill, false, player.ease)
	if suited < bare * 1.8:
		return "a cobalt suit only stretches Cinder's noon from %.0f s to %.0f s" % [bare, suited]
	sky.time = SkyCycle.DAY_SECONDS * 3.0
	player.vitals.heat = 50.0
	await tree.create_timer(1.0).timeout
	if player.vitals.heat <= 50.0:
		return "Cinder's night didn't cool the suit (%.1f)" % player.vitals.heat
	# Rime.
	player.inventory.erase("cobalt_suit")
	save.body = "rime"
	await _frames(tree)
	if player.chill <= dead_moon_night:
		return "Rime's night (%s) is no worse than the dead moon's (%s)" % [player.chill, dead_moon_night]
	if not player.warm:
		return "a heater 3 m off doesn't warm the suit on Rime"
	sky.time = SkyCycle.DAY_SECONDS * 3.5
	await _frames(tree)
	if player.chill <= 0.0 or player.ease > 0.0:
		return "Rime's day is warm (chill %s, ease %s)" % [player.chill, player.ease]
	return ""


func _frames(tree: SceneTree) -> void:
	await tree.process_frame
	await tree.process_frame
