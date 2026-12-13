## Zero-g on the Shard Belt in the real game: standing on a shard you have the belt's light gravity; off
## it over the void you float, keeping your drift and sinking only slowly; the Jump Jet held flies you
## where you look; and Space against a shard's side pushes you off it.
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
	var p: VoidPlayer = there.get("player")
	for i in 900:
		await tree.process_frame
		if p.piloting != null:
			break
	there.call("interact")
	# Arriving high up, the first E only warns of the drop (v14 PT9): E again.
	if p.piloting != null:
		there.call("interact")
	var g: TerrainGen = there.get("terrain_gen")
	p.global_position = Vector3(20, g.height(20.0, 10.0) + 0.3, 10)
	for i in 900:
		await tree.process_frame
		if p.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	for i in 600:
		await tree.physics_frame
		if p.is_on_floor():
			break
	if p.floating:
		return "standing on the landing shard reads as floating"
	# A spot with void 5 m all round it, and the edge of the shard nearest it toward the landing.
	var spot := Vector2.INF
	for r in range(60, 800, 3):
		for k in 24:
			var at := Vector2(r, 0).rotated(TAU * k / 24.0)
			var open := g.void_at(at.x, at.y)
			for j in 8:
				var off := at + Vector2(5, 0).rotated(TAU * j / 8.0)
				open = open and g.void_at(off.x, off.y)
			if open:
				spot = at
				break
		if spot != Vector2.INF:
			break
	if spot == Vector2.INF:
		return "no open void near the landing"
	var home := -spot.normalized()
	var edge := spot
	while edge.length() > 20.0 and g.void_at(edge.x, edge.y):
		edge += home * 0.5
	# The shard's top a little in from its edge, where its side stands at full height.
	var top := g.height(edge.x + home.x * 3.0, edge.y + home.y * 3.0)
	if top < TerrainGen.VOID_DEPTH + 25.0:
		return "the shard by the void spot stands only to %.1f m" % top
	var float_at := Vector3(spot.x, top - 8.0, spot.y)

	# Off the shard: floating, sinking slowly.
	p.global_position = float_at
	p.velocity = Vector3.ZERO
	# Once the game has seen the pilot afloat (on a busy machine that can take a few ticks of full gravity
	# first, "sinking at -0.71 m/s"), from rest again.
	for i in 30:
		await tree.physics_frame
		if p.floating:
			break
	p.global_position = float_at
	p.velocity = Vector3.ZERO
	# v14 D1: a second of physics, counted: a 1 s timer on a busy machine let some 1.07 s of the pull run
	# ("sinking at -0.64 m/s").
	for i in Engine.physics_ticks_per_second:
		await tree.physics_frame
	if not p.floating:
		return "over the void at %s, not floating" % p.global_position
	if p.velocity.y < -0.6:
		return "afloat, sinking at %.2f m/s after a second, a fall" % p.velocity.y
	if not (there.get("save") as SaveData).told.has("zero_g"):
		return "floating, the zero-g hint wasn't told"
	# A drift keeps on.
	p.global_position = float_at
	p.velocity = Vector3(0, 0, 3.0)
	await tree.create_timer(0.6).timeout
	if p.velocity.z < 2.8:
		return "a 3 m/s drift slowed to %.2f in 0.6 s" % p.velocity.z
	# The jet held flies you where you look: up.
	p.inventory = Inventory.merge(p.inventory, {"jump_jet": 1})
	p.module = "jump_jet"
	p.vitals.stamina = p.vitals.max_stamina
	p.global_position = float_at - Vector3(0, 12, 0)
	p.velocity = Vector3.ZERO
	p.view_pitch = VoidPlayer.PITCH_MIN
	await tree.process_frame
	var look := -p.camera.global_basis.z
	Input.action_press("jump")
	await tree.create_timer(0.8).timeout
	Input.action_release("jump")
	if p.velocity.dot(look) < 4.0 or p.vitals.stamina >= p.vitals.max_stamina:
		return "the jet held 0.8 s along %s gave %s (stamina %.0f)" % [look, p.velocity, p.vitals.stamina]

	# Against the shard's side, Space pushes off it, back out over the void.
	p.module = ""
	var beside := edge - home * 1.5
	p.global_position = Vector3(beside.x, top - 4.0, beside.y)
	p.velocity = Vector3(home.x, 0, home.y) * 3.0
	var touched := false
	for i in 360:
		await tree.physics_frame
		if p.get_slide_collision_count() > 0:
			touched = true
			break
	if not touched:
		return "drifting at the shard's side (edge %s, top %.1f) never touched it: at %s" % [edge, top, p.global_position]
	Input.action_press("jump")
	await tree.physics_frame
	await tree.physics_frame
	Input.action_release("jump")
	if p.velocity.dot(Vector3(-home.x, 0, -home.y)) < ZeroG.PUSH_SPEED * 0.3:
		return "Space against the rock didn't push off it: %s" % p.velocity
	return ""
