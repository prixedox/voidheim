## The canopy glider in the real game: it climbs to its height out of a swing's reach, circles, dives on
## you and strikes as it arrives, and falls to the ground when killed. The new worlds' kinds wear their
## dressing: a bloater's sacs, a lurker's fronds, a drone's visor, the Bloom Mother's crown.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.global_position = Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	await tree.create_timer(0.5).timeout
	var problem: String = await _glider(main, player, gen)
	if problem == "":
		problem = await _dressing(main, player)
	return problem


func _glider(main: Node, player: VoidPlayer, gen: TerrainGen) -> String:
	var tree := main.get_tree()
	var c: Creature = main.call("spawn_creature", "canopy_glider", player.global_position + Vector3(0, 0, -14))
	var hits: Array[int] = [0]
	c.struck.connect(func(_c: Creature, _d: float) -> void: hits[0] += 1)
	var climbed := false
	var dove := false
	var lowest := INF
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 20000 and hits[0] == 0:
		await tree.physics_frame
		player.vitals.health = 100.0
		var over := c.global_position.y - gen.height(c.global_position.x, c.global_position.z)
		if over > Creatures.GLIDE_HEIGHT - 1.5:
			climbed = true
			if not c.aloft():
				return "a glider %.1f m up is within a swing's reach" % over
		if c.state == Creature.State.WINDUP:
			dove = true
			lowest = minf(lowest, c.global_position.y - player.global_position.y)
	if not climbed:
		return "the glider never climbed to its height"
	if not dove:
		return "the glider never dove"
	if hits[0] == 0:
		return "the glider's dive never struck a pilot standing still (it came down to %.1f m over them)" % lowest
	# Back up after striking.
	await tree.create_timer(Creatures.CLIMB_SECONDS + 0.5).timeout
	var over := c.global_position.y - gen.height(c.global_position.x, c.global_position.z)
	if over < Creatures.GLIDE_HEIGHT * 0.6:
		return "the glider didn't climb back after its strike (%.1f m up)" % over
	c.take_hit(10000.0, player.global_position, 1.0)
	await tree.create_timer(3.0).timeout
	over = c.global_position.y - gen.height(c.global_position.x, c.global_position.z)
	if over > 0.6:
		return "a dead glider still hangs %.1f m in the air" % over
	c.queue_free()
	return ""


func _dressing(main: Node, player: VoidPlayer) -> String:
	var tree := main.get_tree()
	var wears := {"bloat_crawler": "bloat_sac_0", "vine_stalker": "vine_frond_0", "shard_crawler": "shard_cluster", "hulk_stalker": "hulk_visor",
		"bloom_mother": "bloom_crown", "hulk_core": "core_plating"}
	for kind: String in wears:
		var c: Creature = main.call("spawn_creature", kind, player.global_position + Vector3(0, 0, -20))
		await tree.physics_frame
		var part: Mesh = Creature._models[wears[kind]]
		if not c.find_children("*", "MeshInstance3D", true, false).any(func(m: MeshInstance3D) -> bool: return m.mesh == part):
			return "a %s doesn't wear its %s" % [kind, wears[kind]]
		c.queue_free()
	var bloater: Creature = main.call("spawn_creature", "bloat_crawler", player.global_position + Vector3(0, 0, -20))
	await tree.physics_frame
	var sac: MeshInstance3D = (bloater.get("_sacs") as Array)[0]
	# Over half its beat (about 2.4 s): two samples alone can land either side of a crest at one size.
	var low := sac.scale.x
	var high := low
	var until := Time.get_ticks_msec() + 1200
	while Time.get_ticks_msec() < until:
		await tree.process_frame
		low = minf(low, sac.scale.x)
		high = maxf(high, sac.scale.x)
	if high - low < 0.005:
		return "a bloater's sacs don't pulse"
	bloater.queue_free()
	return ""
