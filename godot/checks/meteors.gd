## Meteor showers in the real game: a ring and a falling whistle warn of each rock; standing still in an aimed one hurts and
## cracks the suit, walking clear of the next one doesn't, and the iron left behind can be picked up.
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
	var w := 1
	while not Meteors.shower(save.world_seed, w, SkyCycle.daylight_at((w + 0.5) * VoidWeather.WINDOW, save.body) < 0.05):
		w += 1
	var aimed: Array = Meteors.impacts(save.world_seed, w).filter(func(h: Dictionary) -> bool: return h.aimed)
	var spot := Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	player.global_position = spot
	await tree.create_timer(0.3).timeout
	player.inventory = {"hand_drill": 1}
	player.vitals.health = 100.0
	player.vitals.breach = 0
	# Stand still through the first aimed rock.
	main.set("_meteor_clock", -1.0)
	sky.time = float(aimed[0].at) - Meteors.LEAD - 0.2
	await tree.process_frame
	await tree.create_timer(0.5).timeout
	var rings := main.get_children().filter(func(n: Node) -> bool: return n is MeteorStrike)
	if rings.is_empty():
		return "no warning ring went up for an aimed rock"
	if not (main.get("audio") as Audio).heard.has("meteor_fall"):
		return "an aimed rock came in without its whistle"
	player.global_position = spot
	await tree.create_timer(Meteors.LEAD + 0.3).timeout
	if player.vitals.health >= 100.0 or player.vitals.breach == 0:
		return "stood in an aimed rock's ring and took nothing (health %.0f, breach %d)" % [player.vitals.health, player.vitals.breach]
	# Standing where it struck, the iron it left is underfoot and picked up at once.
	if Inventory.count(player.inventory, "meteor_iron") != 1 or not (main.get("_meteor_chunks") as Array).is_empty():
		return "the rock's iron wasn't picked up underfoot: pack %s" % [player.inventory]
	# Walk clear of the next aimed rock once its ring is up.
	player.vitals.health = 100.0
	player.vitals.breach = 0
	main.set("_meteor_clock", -1.0)
	sky.time = float(aimed[1].at) - Meteors.LEAD - 0.2
	player.global_position = spot
	await tree.process_frame
	await tree.create_timer(0.5).timeout
	player.global_position = spot + Vector3(Meteors.RADIUS + 2.0, gen.height(60.0 + Meteors.RADIUS + 2.0, 0.0) - spot.y + 0.3, 0)
	await tree.create_timer(Meteors.LEAD + 0.3).timeout
	if player.vitals.health < 100.0:
		return "walked clear of the ring and still got hit (health %.0f)" % player.vitals.health
	return ""
