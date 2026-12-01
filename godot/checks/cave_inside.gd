## Walking into a canyon cave in the real game: the pilot's body passes in through its mouth, down the
## tunnel, across the main chamber and along both passages to the den and the grotto, but not out through
## the chamber's wall; the ground in the halls is the cave's floor; deep in, the sky's light goes (the lamp
## hint comes) and the den's creatures are out; its ore and crystal nodes stand in its halls.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var caves := RegionFeatures.of(gen).filter(func(d: Dictionary) -> bool: return d.kind == "cave" and not (d.den as Array).is_empty())
	if caves.is_empty():
		return "no cave with a den on this world"
	caves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vector2(a.x, a.z).length() < Vector2(b.x, b.z).length())
	var f: Dictionary = caves[0]
	var floor_y := float(f.floor)
	var at := func(local: Vector2, up: float) -> Vector3:
		var p := RegionFeatures.to_world(f, local)
		return Vector3(p.x, floor_y + up, p.y)
	var halls := RegionFeatures.halls(f)
	# Outside the mouth first, for the ground there to come in.
	var outside: Vector3 = at.call(Vector2(0, 19), 0.5)
	player.global_position = outside
	for i in 900:
		await tree.physics_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	await tree.create_timer(0.5).timeout
	if absf(gen.height(outside.x, outside.z) - floor_y) > 2.0:
		return "the ground at the mouth is %.1f m off the cave's floor" % (gen.height(outside.x, outside.z) - floor_y)
	# The pilot's body swept along a line, hitting the rock and ground but not the creatures about.
	var shape := (player.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D)
	var blocked := func(from: Vector3, motion: Vector3) -> bool:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape.shape
		q.transform = Transform3D(shape.transform.basis, from + shape.transform.origin)
		q.motion = motion
		q.collision_mask = player.collision_mask
		var skip: Array[RID] = [player.get_rid()]
		for c: Node in main.get("creatures"):
			skip.append((c as CollisionObject3D).get_rid())
		q.exclude = skip
		var r := player.get_world_3d().direct_space_state.cast_motion(q)
		return r[0] < 1.0
	# The way in and through: mouth, tunnel, chamber, then each passage to its chamber.
	var routes := [
		[Vector2(0, 19), halls[0][0], halls[0][1], halls[1][0]],
		[halls[1][0], halls[2][0], halls[2][1], halls[3][0]],
		[halls[1][0], halls[4][0], halls[4][1], halls[5][0]],
	]
	for route: Array in routes:
		for i in route.size() - 1:
			var from: Vector3 = at.call(route[i], 0.3)
			var to: Vector3 = at.call(route[i + 1], 0.3)
			if blocked.call(from, to - from):
				return "the pilot can't walk the cave from %s to %s (its frame)" % [route[i], route[i + 1]]
	var middle: Vector3 = at.call(halls[1][0], 0.3)
	var through: Vector3 = at.call(halls[1][0] + Vector2(14, -1), 0.3)
	if not blocked.call(middle, through - middle):
		return "the main chamber's side wall lets the pilot through"
	var up: Vector3 = at.call(halls[1][0], 1.0)
	if not blocked.call(up, Vector3(0, 12, 0)):
		return "the main chamber has no roof"
	# Deep in the den: dark, the lamp hint, its creatures out.
	var save: SaveData = main.get("save")
	save.told.erase("cave_dark")
	player.set_lamp(false)
	player.global_position = at.call(halls[3][0], 0.5)
	await tree.create_timer(2.5).timeout
	var sky: SkyCycle = main.get("sky")
	if sky.shade < 0.99:
		return "deep in the den the sky's light isn't shaded (%.2f)" % sky.shade
	if not save.told.has("cave_dark"):
		return "no lamp hint deep in a cave"
	main.call("_rouse_vault_guards")
	var out := (main.get("creatures") as Array).filter(func(c: Creature) -> bool: return (c.guard_id as String).begins_with(f.id + ":den:"))
	if out.size() != (f.den as Array).size():
		return "%d of the den's %d creatures came out" % [out.size(), (f.den as Array).size()]
	# Its nodes stand in its halls, on the floor.
	for n: Dictionary in f.nodes:
		if RegionFeatures.hall_gap(RegionFeatures.to_local(f, Vector2(n.x, n.z)), int(f.get("layout", 0))) > -1.0:
			return "node %s isn't in a hall" % n.id
		if absf(gen.height(n.x, n.z) - floor_y) > 0.01:
			return "node %s isn't on the cave's floor" % n.id
	# Back out in the open the light comes back.
	var back: Vector3 = at.call(Vector2(0, 26), 0.5)
	player.global_position = Vector3(back.x, gen.height(back.x, back.z) + 0.5, back.z)
	await tree.create_timer(2.0).timeout
	if sky.shade > 0.0:
		return "outside the cave it's still shaded"
	return ""
