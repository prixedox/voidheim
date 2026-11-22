## A rover in the real game: a chassis on four wheels settles on its suspension, drives forward under W,
## steers under A, and stays upright.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	# Open ground west of the landing site, heading north: clear of the pod.
	var at := player.global_position + Vector3(-25, 0, 25)
	var sb := ShipBody.new()
	sb.position = Vector3(at.x, gen.height(at.x, at.z) + 2.5, at.z)
	for x in range(-1, 2):
		for z in range(-1, 2):
			sb.ship.add(Vector3i(x, 0, z), "armor")
	sb.ship.add(Vector3i(0, 1, 0), "cockpit")
	for c: Vector3i in [Vector3i(-2, 0, -1), Vector3i(2, 0, -1), Vector3i(-2, 0, 1), Vector3i(2, 0, 1)]:
		sb.ship.add(c, "wheel")
	main.call("_add_ship", sb)
	player.board(sb)
	sb.piloted = true
	await tree.create_timer(3.0).timeout
	if absf(sb.linear_velocity.y) > 0.6:
		return "rover still bouncing on its springs: %s" % sb.linear_velocity
	var start := sb.global_position
	Input.action_press("move_forward")
	await tree.create_timer(4.0).timeout
	Input.action_release("move_forward")
	var moved := Vector2(sb.global_position.x - start.x, sb.global_position.z - start.z).length()
	if moved < 6.0:
		return "W drove the rover only %.2f m (v %s)" % [moved, sb.linear_velocity]
	var yaw := sb.global_rotation.y
	Input.action_press("move_left")
	Input.action_press("move_forward")
	await tree.create_timer(2.5).timeout
	Input.action_release("move_left")
	Input.action_release("move_forward")
	if absf(angle_difference(yaw, sb.global_rotation.y)) < 0.3:
		return "A barely turned the rover (%.2f rad)" % angle_difference(yaw, sb.global_rotation.y)
	if sb.global_basis.y.dot(Vector3.UP) < 0.8:
		return "rover tipped over: up %s" % sb.global_basis.y
	return ""
