## The Shard Belt in the real game: a trip there lands on the landing shard in light gravity under a black
## sky; nickel and helium lie about; the cold bites by day; falling into the void between shards kills.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var sb := ShipBody.new()
	sb.position = Vector3(10, gen.height(10, 10) + SolarSystem.ESCAPE_ALTITUDE + 50.0, 10)
	sb.ship.add(Vector3i.ZERO, "cockpit")
	sb.ship.add(Vector3i(0, -1, 0), "hydrogen_thruster", 3)
	sb.ship.add(Vector3i(1, 0, 0), "hydrogen_tank")
	sb.h2 = 4000.0
	main.call("_add_ship", sb)
	player.board(sb)
	await tree.physics_frame
	main.call("travel", "shard_belt")
	for i in 30:
		await tree.process_frame
	var there := tree.current_scene
	if there == main or there.get("save").body != "shard_belt":
		return "the world did not become the Shard Belt"
	var p2: VoidPlayer = there.get("player")
	for i in 900:
		await tree.process_frame
		if p2.piloting != null:
			break
	there.call("interact")
	# Arriving high up, the first E only warns of the drop (v14 PT9): E again.
	if p2.piloting != null:
		there.call("interact")
	var g2: TerrainGen = there.get("terrain_gen")
	p2.global_position = Vector3(20, g2.height(20.0, 10.0) + 0.3, 10)
	await tree.process_frame
	await tree.process_frame
	for i in 900:
		await tree.process_frame
		if p2.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	if p2.gravity_scale > 0.3:
		return "belt gravity scale %s" % p2.gravity_scale
	(there.get("sky") as SkyCycle).time = SkyCycle.DAY_SECONDS * 30.5
	for i in 3:
		await tree.physics_frame
		await tree.process_frame
	if p2.chill <= 0.0:
		return "no cold at the belt's noon"
	var kinds := {}
	for cx in range(-12, 12):
		for cz in range(-12, 12):
			for n: Dictionary in Nodes.in_cell(g2, cx, cz):
				kinds[n.kind] = true
	for k: String in ["nickel", "helium"]:
		if not kinds.has(k):
			return "no %s near the landing: %s" % [k, kinds.keys()]
	# Into the void.
	var gap := Vector2.INF
	for x in range(80, 600, 5):
		if g2.void_at(x, 0.0):
			gap = Vector2(x, 0.0)
			break
	if gap == Vector2.INF:
		return "no gap east of the landing"
	p2.inventory = {"stone": 5}
	# Light gravity: even 0.3 m takes a moment to settle onto.
	for i in 600:
		await tree.physics_frame
		if p2.is_on_floor():
			break
	# Main notes your footing in its own frame step, which runs after this await resumes: one more frame.
	await tree.process_frame
	await tree.process_frame
	var stood := p2.global_position
	p2.global_position = Vector3(gap.x, TerrainGen.VOID_DEPTH - 2.0, gap.y)
	for i in 10:
		await tree.process_frame
	if not p2.dead:
		return "falling into the void didn't kill"
	var caches: Array = there.get("caches")
	if caches.is_empty() or (caches[-1] as Node3D).global_position.distance_to(stood) > 3.0:
		return "the pack wasn't left where you last stood: %s" % [caches.map(func(c: Node3D) -> Vector3: return c.global_position)]
	return ""
