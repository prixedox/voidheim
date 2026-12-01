## A living world in the real game: herds graze on the ground around you and flocks wheel overhead, all
## standing on the ground or high above it.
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
	# A Living World asks 28M TI since the feeder round (Terraform.STAGES).
	main.set("planet", {"heat": 9000000.0, "pressure": 9000000.0, "oxygen": 6000000.0, "biomass": 7500000.0})
	await tree.create_timer(4.0).timeout
	if fauna.birds.size() != Fauna.BIRDS:
		return "%d birds in a living world" % fauna.birds.size()
	if fauna.grazers.size() < 4:
		return "only %d grazers in a living world" % fauna.grazers.size()
	for g: Dictionary in fauna.grazers:
		var p: Vector3 = g.pos
		if absf(p.y - gen.height(p.x, p.z)) > 0.5:
			return "a grazer floats at %s" % p
	for b: Dictionary in fauna.birds:
		var c: Vector3 = b.centre
		if c.y - gen.height(c.x, c.z) < 15.0:
			return "a flock flies low at %s" % c
	return ""
