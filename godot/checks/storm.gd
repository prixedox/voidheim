## Dust storms in the real game: a warning comes ahead of one; in it the wind howls, the suit burns air twice as fast and
## a crawler that would have seen you doesn't.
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
	var planet: Dictionary = main.get("planet")
	var w := 1
	while not VoidWeather.storm_window(save.world_seed, w, planet) or VoidWeather.storm_window(save.world_seed, w - 1, planet):
		w += 1
	sky.time = w * VoidWeather.WINDOW - 12.0
	await tree.process_frame
	await tree.process_frame
	var said: String = (hud.get("_message") as Label).text
	if not said.begins_with("Dust storm in"):
		return "no warning 12 s before the storm; the HUD says %s" % said
	if player.vitals.air_scale != 1.0:
		return "the air drains faster before the storm: %s" % player.vitals.air_scale
	sky.time = (w + 0.5) * VoidWeather.WINDOW
	player.global_position = Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	var crawler: Creature = main.call("spawn_creature", "crawler", player.global_position + Vector3(0, 0.3, -12))
	await tree.process_frame
	await tree.process_frame
	if not is_equal_approx(player.vitals.air_scale, VoidWeather.STORM_AIR):
		return "mid-storm the suit uses air at %s×" % player.vitals.air_scale
	if (main.get("audio") as Audio).loop_now("storm") < 0.3:
		return "mid-storm the howl is only at %.2f" % (main.get("audio") as Audio).loop_now("storm")
	(hud.get("_message") as Label).text = ""
	await tree.process_frame
	if (hud.get("_message") as Label).text != "":
		return "the storm warning repeated"
	crawler.target = player
	await tree.create_timer(0.6).timeout
	if crawler.state == Creature.State.CHASE:
		return "a crawler 12 m off saw through the storm (sight %s)" % crawler.sight_scale
	return ""
