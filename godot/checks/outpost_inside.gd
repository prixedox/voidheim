## Walking into an abandoned outpost in the real game: the pilot's body passes in through its open doorway
## (the shelter isn't one solid box) though not through its walls, and searches its locker from inside;
## from outside its wall E only says the locker is inside.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var field: PointField = main.get("points")
	var outposts := field.points.filter(func(p: Dictionary) -> bool: return p.kind == "outpost")
	if outposts.is_empty():
		return "no outpost on this world"
	# The flattest outpost, so the ground round it doesn't rise above its deck.
	var bumps := func(o: Dictionary) -> float:
		var lo := INF
		var hi := -INF
		for k in 16:
			var q := Vector2(o.x, o.z) + Vector2.from_angle(TAU * k / 16.0) * (4.0 if k % 2 == 0 else 2.0)
			lo = minf(lo, gen.height(q.x, q.y))
			hi = maxf(hi, gen.height(q.x, q.y))
		return hi - lo
	outposts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return bumps.call(a) < bumps.call(b))
	var p: Dictionary = outposts[0]
	var save: SaveData = main.get("save")
	var yaw := float(p.yaw)
	var local := func(lx: float, lz: float) -> Vector3: return Vector3(lx, 0, lz).rotated(Vector3.UP, yaw) + Vector3(p.x, 0, p.z)
	# Outside the left wall first: no search.
	var beside: Vector3 = local.call(-2.6, -1.2)
	player.global_position = Vector3(beside.x, gen.height(beside.x, beside.z) + 0.5, beside.z)
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED and field.built.has(p.id):
			break
	await tree.create_timer(0.5).timeout
	main.call("interact")
	if save.looted.has(p.id):
		return "the outpost was searched from outside its wall"
	# Outside the doorway, then walk in through it.
	var door: Vector3 = local.call(0.6, 3.2)
	var node: Node3D = field.built[p.id]
	player.global_position = Vector3(door.x, maxf(gen.height(door.x, door.z), node.global_position.y) + 0.4, door.z)
	await tree.create_timer(0.5).timeout
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	# The pilot's body swept from outside the doorway to the locker meets nothing; swept the same way
	# through the side wall, it hits the wall.
	var deck := node.global_position.y + 0.15
	var from: Vector3 = local.call(0.6, 3.2)
	var into: Vector3 = local.call(0.6, -0.6)
	from.y = deck + 0.05
	into.y = deck + 0.05
	var start := Transform3D(Basis(), from)
	if player.test_move(start, into - from):
		return "the pilot can't pass through the outpost's doorway (from %s to %s)" % [from, into]
	var side: Vector3 = local.call(-3.2, -0.3)
	side.y = deck + 0.05
	var to_side: Vector3 = local.call(-0.6, -0.3)
	to_side.y = deck + 0.05
	if not player.test_move(Transform3D(Basis(), side), to_side - side):
		return "the outpost's side wall lets the pilot through"
	player.global_position = into
	await tree.physics_frame
	if not Points.can_search(p, player.global_position):
		return "inside the outpost at %s doesn't count as inside" % player.global_position
	main.call("interact")
	if not save.looted.has(p.id):
		return "searching inside the outpost did nothing"
	return ""
