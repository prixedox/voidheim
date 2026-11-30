## A living world in the real game: the ground is darker and glossier than a dead moon's, and its dry
## nights chirp with insects and croak with frog-like callers, which a dead moon's nights don't. The frogs
## call by the lakes only: far inland the night is insects alone.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var audio: Audio = main.get("audio")
	var sky: SkyCycle = main.get("sky")
	var ground: ShaderMaterial = (main.get("terrain") as Node).get("material")
	var seed: int = (main.get("save") as SaveData).world_seed
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	# A dry night, so rain neither wets the ground nor hushes the night.
	var living := {"heat": 5000000.0, "pressure": 5000000.0, "oxygen": 5000000.0, "biomass": 5000000.0}
	var night := SkyCycle.DAY_SECONDS * 0.95
	while VoidWeather.rain(seed, night, living) > 0.0:
		night += SkyCycle.DAY_SECONDS
	sky.time = night
	main.set("planet", {})
	await tree.create_timer(0.5).timeout
	var dead_wet := float(ground.get_shader_parameter("wet"))
	if dead_wet > 0.01 or audio.loop_now("crickets") > 0.01 or audio.loop_now("frogs") > 0.01:
		return "a dead moon is wet (%s) or sings at night (%s, %s)" % [dead_wet, audio.loop_now("crickets"), audio.loop_now("frogs")]
	main.set("planet", living)
	await tree.create_timer(0.5).timeout
	if float(ground.get_shader_parameter("wet")) < 0.9:
		return "a living world's ground is only %s wet" % ground.get_shader_parameter("wet")
	# A lakeshore and a spot far inland, found on the seed's ground (the player held still at each).
	var gen: TerrainGen = main.get("terrain_gen")
	var level := player.water_level
	var shore_at := Vector3.INF
	var inland_at := Vector3.INF
	for i in 4000:
		var x := float(i % 80) * 25.0 - 1000.0
		var z := float(i / 80) * 25.0 - 600.0
		var h := gen.height(x, z)
		if h <= level + 0.5:
			continue
		var near := Terraform.shore(gen.height, x, z, level)
		if near >= 0.8 and shore_at == Vector3.INF:
			shore_at = Vector3(x, h + 0.3, z)
		elif near == 0.0 and inland_at == Vector3.INF:
			inland_at = Vector3(x, h + 0.3, z)
	if shore_at == Vector3.INF or inland_at == Vector3.INF:
		return "no lakeshore (%s) or inland spot (%s) on this seed at water %s" % [shore_at, inland_at, level]
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = shore_at
	await tree.create_timer(1.0).timeout
	if audio.loop_now("crickets") < 0.5 or audio.loop_now("frogs") < 0.5:
		return "a living world's lakeside night is quiet: crickets %s, frogs %s" % [audio.loop_now("crickets"), audio.loop_now("frogs")]
	player.global_position = inland_at
	await tree.create_timer(1.0).timeout
	if audio.loop_now("crickets") < 0.5 or audio.loop_now("frogs") > 0.1:
		return "far inland at night: crickets %s, frogs %s (want insects only)" % [audio.loop_now("crickets"), audio.loop_now("frogs")]
	player.global_position = shore_at
	player.process_mode = Node.PROCESS_MODE_INHERIT
	sky.time = night - SkyCycle.DAY_SECONDS * 0.45
	await tree.create_timer(0.5).timeout
	if audio.loop_now("crickets") > 0.1:
		return "insects chirp by day (%s at daylight %s)" % [audio.loop_now("crickets"), sky.daylight()]
	return ""
