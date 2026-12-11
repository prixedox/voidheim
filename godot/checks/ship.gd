## Ships in the real game: a lander built of blocks rests on the ground; boarded, up-thrust lifts it;
## let go, the dampeners stop it and it hovers level; E over that drop warns first, and E again puts you
## back on your feet beside it.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var at := player.global_position + Vector3(8, 0, 0)
	var sb := ShipBody.new()
	# Low enough to drop onto its thrusters, high enough that nothing starts inside the ground.
	sb.position = Vector3(at.x, gen.height(at.x, at.z) + 5.5, at.z)
	for x in range(-1, 2):
		for z in range(-1, 2):
			sb.ship.add(Vector3i(x, 0, z), "armor")
	sb.ship.add(Vector3i(0, 1, 0), "cockpit")
	for c: Vector3i in [Vector3i(-1, -1, -1), Vector3i(1, -1, -1), Vector3i(-1, -1, 1), Vector3i(1, -1, 1)]:
		sb.ship.add(c, "ion_thruster", 3)
	sb.ship.add(Vector3i(1, 1, 0), "gyro")
	# Nozzles up and to every side, so the dampeners can brake along every axis.
	for c: Vector3i in [Vector3i(-1, 1, -1), Vector3i(1, 1, 1)]:
		sb.ship.add(c, "ion_thruster", 2)
	for side: Array in [[Vector3i(2, 0, 0), 0], [Vector3i(-2, 0, 0), 1], [Vector3i(0, 0, 2), 4], [Vector3i(0, 0, -2), 5]]:
		sb.ship.add(side[0], "ion_thruster", side[1])
	main.call("_add_ship", sb)
	await tree.create_timer(3.0).timeout
	var rest := sb.global_position.y
	if absf(sb.linear_velocity.y) > 0.5:
		return "lander still moving after 3 s on the ground: %s" % sb.linear_velocity
	player.board(sb)
	# Hold Space, as a pilot would.
	Input.action_press("jump")
	await tree.create_timer(2.5).timeout
	Input.action_release("jump")
	if sb.global_position.y < rest + 3.0:
		return "up-thrust lifted %.2f m (rest %.2f, mass %d, freeze %s, sleeping %s, gscale %s, process %s, in tree %s, inside %s)" % [sb.global_position.y - rest, rest, sb.mass, sb.freeze, sb.sleeping, sb.gravity_scale, sb.process_mode, sb.is_inside_tree(), sb.get_child_count()]
	# Let go: the dampeners hold it where it is.
	await tree.create_timer(4.5).timeout
	if sb.linear_velocity.length() > 1.0:
		return "dampeners did not stop the lander: velocity %s, up %s" % [sb.linear_velocity, sb.global_basis.y]
	if sb.global_basis.y.dot(Vector3.UP) < 0.95:
		return "lander tipped over while hovering: up %s" % sb.global_basis.y
	# v14 PT9: hovering this high, stepping out is a fall that hurts: the first E only warns.
	var drop := sb.global_position.y + 1.0 - gen.height(sb.global_position.x, sb.global_position.z)
	main.call("interact")
	if player.piloting == null:
		return "E stepped out over a %.0f m drop without a warning" % drop
	var said: String = (main.get("hud").get("_message") as Label).text
	if not said.contains("drop"):
		return "E over a %.0f m drop held the pilot back without saying why: \"%s\"" % [drop, said]
	main.call("interact")
	if player.piloting != null:
		return "E again did not leave the ship"
	return ""
