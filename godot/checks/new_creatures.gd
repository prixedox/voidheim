## The six kinds the "More creatures" round added, in the real game: each lives in a region of its world's
## table, moves when it sees you, strikes a pilot standing still, and when killed puts its drops in your
## pack. Fails if any of them is missing from Creatures.DEFS.
extends RefCounted

const KINDS := ["dust_kite", "grit_spitter", "ash_kite", "snow_lurker", "thorn_hound", "drift_borer"]


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	for kind: String in KINDS:
		if not Creatures.DEFS.has(kind):
			return "%s isn't a creature" % kind
		if (Creatures.DEFS[kind].get("regions", []) as Array).is_empty():
			return "%s lives in no region" % kind
	player.global_position = Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	await tree.create_timer(0.5).timeout
	for kind: String in KINDS:
		var problem: String = await _one(main, player, kind)
		if problem != "":
			return problem
	return ""


func _one(main: Node, player: VoidPlayer, kind: String) -> String:
	var tree := main.get_tree()
	# A spitter strikes from where it stands once in range, so it starts beyond its spit, inside its sight.
	var spit: Dictionary = Creatures.DEFS[kind].get("spit", {})
	var off := 9.0 if spit.is_empty() else minf(float(spit.range) + 5.0, float(Creatures.DEFS[kind].sight) - 1.0)
	# A lurker lies in wait until prey comes inside Creatures.LURK_REACH.
	if Creatures.DEFS[kind].get("lurk", false):
		off = Creatures.LURK_REACH - 2.0
	var c: Creature = main.call("spawn_creature", kind, player.global_position + Vector3(0, 0, -off))
	var hits: Array[int] = [0]
	c.struck.connect(func(_c: Creature, _d: float) -> void: hits[0] += 1)
	await tree.create_timer(0.3).timeout
	var start := c.global_position
	var moved := 0.0
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 25000 and hits[0] == 0:
		await tree.physics_frame
		player.vitals.health = 1e6
		if is_instance_valid(c):
			moved = maxf(moved, (c.global_position - start).length())
	if not is_instance_valid(c):
		return "the %s vanished before it struck" % kind
	if moved < 1.0:
		return "the %s never moved (%.2f m)" % [kind, moved]
	if hits[0] == 0:
		return "the %s never struck a pilot standing still" % kind
	# Killed, its drops land in the pack.
	var before := player.inventory.duplicate()
	for i in 600:
		if c.state != Creature.State.BURROW:
			break
		await tree.physics_frame
	c.take_hit(1e6, player.global_position, 1.0)
	await tree.create_timer(0.3).timeout
	var gained := false
	for item: String in Creatures.DEFS[kind].drops:
		if Inventory.count(player.inventory, item) > Inventory.count(before, item):
			gained = true
	if not gained:
		return "the %s dropped nothing into the pack" % kind
	if is_instance_valid(c):
		c.queue_free()
	await tree.create_timer(0.3).timeout
	return ""
