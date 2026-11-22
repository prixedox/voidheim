## Swimming in the real game: on a planet with lakes, a player dropped into deep water floats up to the
## surface and stays there rather than walking the bottom.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	main.set("planet", {"heat": 60000.0, "pressure": 60000.0, "oxygen": 30000.0})
	var level := float(Terraform.atmosphere(main.get("planet")).water_level)
	# The deepest water near the landing site.
	var spot := Vector3.ZERO
	var depth := 0.0
	for x in range(-400, 400, 16):
		for z in range(-400, 400, 16):
			var h := gen.height(x, z)
			if level - h > depth:
				depth = level - h
				spot = Vector3(x, h, z)
	if depth < 4.0:
		return "no water deeper than 4 m near the landing site (level %s, deepest %s)" % [level, depth]
	player.global_position = spot + Vector3(0, 0.5, 0)
	await tree.create_timer(8.0).timeout
	var below := level - player.global_position.y
	if below > VoidPlayer.SWIM_DEPTH + 0.5:
		return "swimmer sank: %.2f m under the surface over %.1f m of water" % [below, depth]
	return ""

