## Creature life in the real game: a crawler pack circles and sends one in at a time; a burrowing crawler
## shows its dust a second or more before it strikes; a struck grazer's herd bolts with it.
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
	var problem: String = await _pack(main, player)
	if problem == "":
		problem = await _burrow(main, player)
	if problem == "":
		problem = await _herd(main, player)
	return problem


func _pack(main: Node, player: VoidPlayer) -> String:
	var tree := main.get_tree()
	var pack: Array[Creature] = main.call("spawn_band", "crawler", player.global_position + Vector3(0, 0, -9), 3)
	var circled := 0
	var most_in := 0
	# Eight seconds: members that tunnelled in spend the first few under the ground.
	for i in 480:
		await tree.physics_frame
		player.vitals.health = 100.0
		var going_in := 0
		for c in pack:
			if c.state in [Creature.State.WINDUP, Creature.State.RECOVER]:
				going_in += 1
			var d := Vector2(c.global_position.x - player.global_position.x, c.global_position.z - player.global_position.z).length()
			if c.state == Creature.State.CHASE and c.band.darter != c and d > 3.5 and d < 7.0:
				circled += 1
		most_in = maxi(most_in, going_in)
	# v14 PT8/PT12: one despawns (freed far from every pilot) while the rest hunt on: it leaves the band
	# the next time the band picks a darter, rather than reaching a typed filter freed.
	var band: CreatureBand = pack[0].band
	pack[0].queue_free()
	for i in 240:
		await tree.physics_frame
		player.vitals.health = 100.0
	if band.members.size() != pack.size() - 1:
		return "a despawned pack member stayed in its band (%d members for %d left)" % [band.members.size(), pack.size() - 1]
	for k in range(1, pack.size()):
		pack[k].queue_free()
	if most_in > 1:
		return "%d of a pack struck at once" % most_in
	if circled < 100:
		return "the pack hardly circled (%d member-frames on the ring)" % circled
	return ""


func _burrow(main: Node, player: VoidPlayer) -> String:
	var tree := main.get_tree()
	var c: Creature = main.call("spawn_creature", "crawler", player.global_position + Vector3(0, 0, -12))
	await tree.physics_frame
	c.call("_enter", Creature.State.BURROW)
	var surfaced := -1.0
	# Lambdas capture locals by value, so the strike time goes in a shared array.
	var struck_at: Array[float] = [-1.0]
	var dust_seen := false
	var started := Time.get_ticks_msec() / 1000.0
	c.struck.connect(func(_c: Creature, _d: float) -> void: struck_at[0] = Time.get_ticks_msec() / 1000.0 - started)
	var puffs_before := main.find_children("*", "CPUParticles3D", false, false).size()
	for i in 900:
		await tree.physics_frame
		player.vitals.health = 100.0
		if c.state == Creature.State.BURROW and c.collision_layer != 0:
			return "a burrowed crawler can still be struck"
		if surfaced < 0.0 and c.state == Creature.State.EMERGE:
			surfaced = Time.get_ticks_msec() / 1000.0 - started
			dust_seen = main.find_children("*", "CPUParticles3D", false, false).size() > puffs_before
		if struck_at[0] >= 0.0:
			break
	c.queue_free()
	var struck := struck_at[0]
	if surfaced < 0.0 or struck < 0.0:
		return "the burrowing crawler never surfaced (%.1f) or struck (%.1f)" % [surfaced, struck]
	if not dust_seen:
		return "the crawler tunnelled without a dust trail"
	if struck - surfaced < 1.0:
		return "the crawler struck %.2f s after its dust burst up, under a second" % (struck - surfaced)
	return ""


func _herd(main: Node, player: VoidPlayer) -> String:
	var tree := main.get_tree()
	var herd: Array[Creature] = main.call("spawn_band", "grazer", player.global_position + Vector3(0, 0, -6), 4)
	await tree.create_timer(0.3).timeout
	var start := herd.map(func(g: Creature) -> float: return g.global_position.distance_to(player.global_position))
	herd[0].take_hit(5.0, player.global_position, 1.0)
	await tree.create_timer(1.5).timeout
	var problems := []
	for i in herd.size():
		var now := herd[i].global_position.distance_to(player.global_position)
		if now < float(start[i]) + 3.0:
			problems.append("grazer %d stayed (%.1f m to %.1f m)" % [i, start[i], now])
	for g in herd:
		g.queue_free()
	return "; ".join(problems)
