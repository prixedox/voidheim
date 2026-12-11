## Run (not part of verify): godot --headless --path godot -- --check=../playtest/pt_landings
## Playtest round: first landings. A new pilot (the start's vitals) flies to every other world, steps out by
## the ship and stands there three game minutes at 4x speed: health, oxygen, heat and creatures near every
## half minute, and what kills it if anything, to /tmp/outhold-playtest/landings.txt.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	DirAccess.make_dir_recursive_absolute("/tmp/outhold-playtest")
	await _awake(tree)
	var out := PackedStringArray()
	for body: String in ["cinder", "rime", "verdance", "shard_belt", "ring_station"]:
		await _fly(tree, body)
		var m := tree.current_scene
		var p: VoidPlayer = m.get("player")
		p.vitals = Vitals.new()
		var sky: Node = m.get("sky")
		out.append("== %s, landed at %.2f of the day" % [body, fmod(sky.time, SkyCycle.DAY_SECONDS) / SkyCycle.DAY_SECONDS])
		Engine.time_scale = 4.0
		var t_end: float = sky.time + 180.0
		var next := 0.0
		var died := ""
		while sky.time < t_end:
			await tree.process_frame
			if sky.time >= next:
				next = sky.time + 30.0
				var near := 0
				for c: Creature in (m.get("creatures") as Array):
					if is_instance_valid(c) and c.global_position.distance_to(p.global_position) < 30.0:
						near += 1
				out.append("  +%3.0f s  hp %3.0f  o2 %3.0f  heat %5.1f  creatures near %d" % [180.0 - (t_end - sky.time), p.vitals.health, p.vitals.oxygen, p.vitals.heat, near])
			if p.dead:
				died = "dead after %.0f s: hp %.0f o2 %.0f heat %.1f" % [180.0 - (t_end - sky.time), p.vitals.health, p.vitals.oxygen, p.vitals.heat]
				break
		Engine.time_scale = 1.0
		out.append("  " + (died if died != "" else "alive after three minutes"))
		if p.dead:
			for i in 600:
				await tree.process_frame
				if not p.dead:
					break
	print("landing ", "\n landing ".join(out))
	var f := FileAccess.open("/tmp/outhold-playtest/landings.txt", FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	return ""


## Board a fresh ship above the pilot, travel to `body`, step out and wait until awake there.
func _fly(tree: SceneTree, body: String) -> void:
	var main := tree.current_scene
	var player: VoidPlayer = main.get("player")
	var sb := ShipBody.new()
	sb.position = player.global_position + Vector3(0, SolarSystem.ESCAPE_ALTITUDE + 50.0, 0)
	sb.ship.add(Vector3i.ZERO, "cockpit")
	sb.ship.add(Vector3i(0, -1, 0), "hydrogen_thruster", 3)
	sb.ship.add(Vector3i(1, 0, 0), "hydrogen_tank")
	sb.h2 = 4000.0
	main.call("_add_ship", sb)
	player.board(sb)
	await tree.physics_frame
	main.call("travel", body)
	for i in 30:
		await tree.process_frame
	var there := tree.current_scene
	var p: VoidPlayer = there.get("player")
	for i in 900:
		await tree.process_frame
		if p.piloting != null:
			break
	# Set down by hand, 3 m over the ground (as R1's bench does): stepping out where the ship arrives, high
	# over the land, is a fall no one lives through.
	if p.piloting != null:
		var gen: TerrainGen = there.get("terrain_gen")
		p.piloting.global_position.y = gen.height(p.piloting.global_position.x, p.piloting.global_position.z) + 3.0
		p.piloting.linear_velocity = Vector3.ZERO
		for i in 10:
			await tree.physics_frame
	there.call("interact")
	# Arriving high up, the first E only warns of the drop (v14 PT9): E again.
	if p.piloting != null:
		there.call("interact")
	await _awake(tree)


func _awake(tree: SceneTree) -> void:
	for i in 1200:
		await tree.process_frame
		var p: VoidPlayer = tree.current_scene.get("player")
		if p != null and p.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	for i in 120:
		await tree.process_frame
