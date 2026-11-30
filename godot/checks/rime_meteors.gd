## Meteors keep to a thawing Rime's shorter nights in the real game (v11 K5): in a shower window whose
## middle is night on a cold Rime but day on a warm one, a warm Rime sees no warning ring and a cold one
## does.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var sky: SkyCycle = main.get("sky")
	var save: SaveData = main.get("save")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	save.body = "rime"
	sky.set_body("rime")
	var warm := Cold.ENDS_AT_HEAT
	var w := ceili(Meteors.GRACE / VoidWeather.WINDOW)
	while not (Meteors.at_night(w, "rime") and not Meteors.at_night(w, "rime", warm) and Meteors.shower(save.world_seed, w, true, main.call("_pressure"))):
		w += 1
		if w > 100000:
			return "no shower window falls in the night a thaw takes away"
	var first: Dictionary = Meteors.impacts(save.world_seed, w)[0]
	player.global_position = Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	await tree.create_timer(0.3).timeout
	for heat: float in [warm, 0.0]:
		(main.get("planet") as Dictionary)["heat"] = heat
		main.set("_meteor_clock", -1.0)
		sky.time = float(first.at) - Meteors.LEAD - 0.2
		await tree.process_frame
		await tree.create_timer(0.5).timeout
		var rings := main.get_children().filter(func(n: Node) -> bool: return n is MeteorStrike)
		if heat > 0.0 and not rings.is_empty():
			return "a meteor fell in a warm Rime's daylight (window %d, daylight %.2f)" % [w, sky.daylight()]
		if heat == 0.0 and rings.is_empty():
			return "no meteor fell in a cold Rime's night (window %d)" % w
	return ""
