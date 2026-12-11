## Run (not part of verify): godot --headless --path godot -- --check=../playtest/pt_arena
## Playtest round: the creature arena. Each creature that strikes is set 8 m in front of a pilot who can't
## die, and its first three wind-ups and blows are timed: how long from the wind-up (its sound and the dodge
## hint) to the blow, how hard it hits, how far off it stands when it does. Written to /tmp/outhold-playtest/arena.txt.
extends RefCounted

var _events: Array = []


func run(main: Node) -> String:
	var tree := main.get_tree()
	DirAccess.make_dir_recursive_absolute("/tmp/outhold-playtest")
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var out := PackedStringArray()
	var kinds: Array = Creatures.DEFS.keys()
	kinds.sort()
	for kind: String in kinds:
		if Creatures.windup_sound(kind) == "":
			continue
		var at := Vector3(40, 0, 40)
		player.global_position = Vector3(at.x, gen.height(at.x, at.z) + 0.3, at.z)
		player.velocity = Vector3.ZERO
		for i in 60:
			await tree.physics_frame
		var c: Creature = main.call("spawn_creature", kind, Vector3(at.x, 0, at.z - 8.0))
		_events.clear()
		c.telegraphed.connect(func(_c: Creature) -> void: _events.append(["wind", Time.get_ticks_msec(), c.global_position.distance_to(player.global_position)]))
		c.struck.connect(func(_c: Creature, dmg: float) -> void: _events.append(["blow", Time.get_ticks_msec(), c.global_position.distance_to(player.global_position), dmg]))
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 25000 and _events.filter(func(e: Array) -> bool: return e[0] == "blow").size() < 3 and is_instance_valid(c):
			player.vitals.health = player.vitals.max_health
			player.global_position = Vector3(at.x, player.global_position.y, at.z)
			await tree.process_frame
		var leads := []
		var wind_at := -1
		var first := -1
		var dmgs := []
		var dist := []
		for e: Array in _events:
			if e[0] == "wind":
				wind_at = e[1]
			elif e[0] == "blow":
				if first < 0:
					first = e[1] - t0
				leads.append(e[1] - wind_at if wind_at >= 0 else -1)
				dmgs.append(snappedf(e[3], 0.1))
				dist.append(snappedf(e[2], 0.1))
				wind_at = -1
		out.append("%s: first blow %s ms, wind-up to blow %s ms, damage %s, from %s m, winds %d" % [kind, first, leads, dmgs, dist, _events.filter(func(e: Array) -> bool: return e[0] == "wind").size()])
		print("arena ", out[-1])
		if is_instance_valid(c):
			c.queue_free()
		await tree.process_frame
	var f := FileAccess.open("/tmp/outhold-playtest/arena.txt", FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	return ""
