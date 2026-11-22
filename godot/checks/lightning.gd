## Lightning in the real game: on a rain-stage planet, in heavy rain, a bolt is announced by a ring and
## strikes the pilot standing on a ridge; down in a hollow the bolts fall elsewhere.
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
	var planet := {"heat": 40000.0, "pressure": 40000.0, "oxygen": 20000.0, "biomass": 0.0}
	main.set("planet", planet)
	if not Hazards.dangers(planet).has("lightning"):
		return "a rain-stage planet holds no lightning"
	# A ridge and a hollow nearby.
	var ridge := Vector3.INF
	var hollow := Vector3.INF
	for x in range(-800, 801, 16):
		for z in range(-800, 801, 16):
			var p := Vector3(x, gen.height(x, z), z)
			var above: float = main.call("_above_surroundings", p)
			if above > Hazards.HIGH_GROUND + 0.5 and ridge == Vector3.INF:
				ridge = p
			elif above < -1.0 and hollow == Vector3.INF and p.y > float(main.get("player").water_level) + 1.0:
				hollow = p
	if ridge == Vector3.INF or hollow == Vector3.INF:
		return "no ridge or hollow found to test on"
	# The first bolt warned in heavy rain.
	var warn := -1.0
	var w := 1
	while warn < 0.0 and w < 2000:
		for b: Dictionary in Hazards.bolts(save.world_seed, w):
			var t := float(b.at) - Hazards.BOLT_LEAD
			if VoidWeather.rain(save.world_seed, t, planet) >= 0.9 and VoidWeather.rain(save.world_seed, t + 12.0, planet) >= 0.9:
				warn = t
				break
		w += 1
	if warn < 0.0:
		return "no heavy rain with a bolt in it"
	player.global_position = ridge + Vector3(0, 0.3, 0)
	player.vitals.health = 100.0
	main.set("_bolt_clock", -1.0)
	sky.time = warn - 0.2
	await tree.process_frame
	await tree.create_timer(0.5).timeout
	if main.get_children().filter(func(n: Node) -> bool: return n is LightningStrike).is_empty():
		return "no warning ring went up on the ridge"
	player.global_position = ridge + Vector3(0, 0.3, 0)
	await tree.create_timer(Hazards.BOLT_LEAD + 0.3).timeout
	if player.vitals.health >= 100.0:
		return "the bolt didn't strike the pilot on the ridge (%.0f m above the land around)" % main.call("_above_surroundings", ridge)
	# Down in the hollow, the next bolts fall elsewhere.
	player.global_position = hollow + Vector3(0, 0.3, 0)
	player.vitals.health = 100.0
	await tree.create_timer(Hazards.BOLT_EVERY * 1.6).timeout
	if player.vitals.health < 100.0:
		return "a bolt struck the pilot down in a hollow"
	return ""
