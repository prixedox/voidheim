## A big base is a big target, in the real game: through a meteor shower, rocks fall on a base of many
## machines (even with you sheltered in the pod) and knock several out, each announced; a base of two
## machines takes fewer.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var sky: SkyCycle = main.get("sky")
	var save: SaveData = main.get("save")
	var base: Base = main.get("base")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.global_position = (main.get("pod") as Node3D).global_position + Vector3(0, 1.0, 0)
	await tree.create_timer(0.5).timeout
	if not main.call("_sheltered"):
		return "the pilot isn't sheltered in the pod"
	var big: Array[String] = []
	for i in 24:
		var key := "fac:%d:%d" % [40 + (i % 6) * 3, 40 + (i / 6) * 3]
		base.place(key, "solar_panel", 0.0, {"dir": 0})
		big.append(key)
	var knocked_big := await _shower(main, 1, big)
	for key in big:
		base.remove(key)
	var small: Array[String] = ["fac:40:40", "fac:43:40"]
	for key in small:
		base.place(key, "solar_panel", 0.0, {"dir": 0})
	var knocked_small := await _shower(main, 60, small)
	if knocked_big < 3:
		return "a base of 24 machines lost only %d to a whole shower" % knocked_big
	if knocked_small >= knocked_big:
		return "two machines lost %d to a shower, as many as 24 did (%d)" % [knocked_small, knocked_big]
	return ""


## Runs the clock through the first shower from window `from` on, and counts how many of `keys` went
## offline.
func _shower(main: Node, from: int, keys: Array[String]) -> int:
	var tree := main.get_tree()
	var sky: SkyCycle = main.get("sky")
	var save: SaveData = main.get("save")
	var base: Base = main.get("base")
	var w := from
	while not Meteors.shower(save.world_seed, w, SkyCycle.daylight_at((w + 0.5) * VoidWeather.WINDOW, save.body) < 0.05):
		w += 1
	main.set("_meteor_clock", -1.0)
	sky.time = w * VoidWeather.WINDOW
	await tree.process_frame
	while sky.time < (w + 1) * VoidWeather.WINDOW:
		sky.time += 1.5
		await tree.process_frame
	await tree.create_timer(Meteors.LEAD + 0.5).timeout
	return keys.filter(func(k: String) -> bool: return base.is_offline(k)).size()
