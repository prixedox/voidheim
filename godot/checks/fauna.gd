## Animal life in the real game: none on a dead moon; at Grass, fish swim in the lakes around a swimmer,
## and E catches one.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var fauna: Fauna = main.get("fauna")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	await tree.create_timer(1.0).timeout
	if not fauna.fish.is_empty() or not fauna.insects.is_empty():
		return "life on a dead moon: %d fish, %d insects" % [fauna.fish.size(), fauna.insects.size()]
	main.set("planet", {"heat": 105000.0, "pressure": 105000.0, "oxygen": 60000.0, "biomass": 30000.0})
	var level := float(Terraform.atmosphere(main.get("planet")).water_level)
	var spot := Vector3.ZERO
	var depth := 0.0
	for x in range(-400, 400, 16):
		for z in range(-400, 400, 16):
			var h := gen.height(x, z)
			if level - h > depth:
				depth = level - h
				spot = Vector3(x, h, z)
	if depth < 4.0:
		return "no lake deeper than 4 m at Grass (level %s, deepest %s)" % [level, depth]
	player.global_position = spot + Vector3(0, 0.5, 0)
	await tree.create_timer(4.0).timeout
	if fauna.fish.is_empty():
		return "no fish in the lake around a swimmer at Grass"
	# Swim up to the nearest fish and catch it.
	var near: Dictionary = fauna.fish[0]
	for f: Dictionary in fauna.fish:
		if (f.pos as Vector3).distance_to(player.global_position) < (near.pos as Vector3).distance_to(player.global_position):
			near = f
	player.global_position = (near.pos as Vector3) - Vector3(0, 0.8, 0)
	main.call("interact")
	if Inventory.count(player.inventory, "fish") != 1:
		return "E beside a fish caught nothing (pack %s)" % [player.inventory]
	return ""
