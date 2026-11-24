## Footprints and tyre tracks in the real game: walking on bare ground leaves alternating boot prints,
## a rover rolling leaves tyre track, and both fade away within a minute.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var tracks: Tracks = main.get("tracks")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var start := player.global_position + Vector3(-25, 0, 25)
	player.global_position = Vector3(start.x, gen.height(start.x, start.z) + 0.3, start.z)
	await tree.create_timer(0.5).timeout
	Input.action_press("move_forward")
	await tree.create_timer(3.0).timeout
	Input.action_release("move_forward")
	var walked := tracks.showing()
	if walked < 4:
		return "three seconds' walk left %d boot prints" % walked
	var feet := []
	for d: Decal in tracks.find_children("*", "Decal", false, false):
		if d.visible:
			feet.append(d.global_position)
	var a: Vector3 = feet[feet.size() - 2]
	var b: Vector3 = feet[feet.size() - 1]
	var walk := Vector3(player.velocity.x, 0, player.velocity.z)
	if a.distance_to(b) < 0.3 or a.distance_to(b) > 1.6:
		return "boot prints %.2f m apart" % a.distance_to(b)
	for d: Decal in tracks.find_children("*", "Decal", false, false):
		if d.visible and absf(d.global_position.y - gen.height(d.global_position.x, d.global_position.z)) > 0.05:
			return "a boot print floats %.2f m off the ground" % (d.global_position.y - gen.height(d.global_position.x, d.global_position.z))
	tracks._process(Tracks.FADE + 1.0)
	if tracks.showing() != 0:
		return "%d prints outlived a minute" % tracks.showing()
	var sb := ShipBody.new()
	var at := start + Vector3(10, 0, 0)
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
	tracks._process(Tracks.FADE + 1.0)
	Input.action_press("move_forward")
	await tree.create_timer(3.0).timeout
	Input.action_release("move_forward")
	if tracks.showing() < 12:
		return "three seconds' drive left %d tyre prints (rover wheels touching: %d)" % [tracks.showing(), sb.wheels_down(main.get("terrain_gen")).size()]
	if walk == Vector3.ZERO:
		return "the pilot never walked"
	return ""
