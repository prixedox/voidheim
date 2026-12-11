## I8's kinds in the real game: a spitter's glob hits a pilot who stands still from well outside a blade's
## reach and misses one who steps aside; a borer tunnels in, surfaces, strikes and goes back under, and lands
## its strike on a pilot swinging at it as it surfaces (v14 PT10); one hound
## seeing you wakes its whole pack; a scuttler makes off with a dropped pack's biggest stack and drops it
## where it dies; and each wears its dressing.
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
	for step: Callable in [_spitter, _borer, _pack, _thief, _dressing]:
		var problem: String = await step.call(main, player, gen)
		if problem != "":
			return problem
	return ""


func _spitter(main: Node, player: VoidPlayer, _gen: TerrainGen) -> String:
	var tree := main.get_tree()
	var c: Creature = main.call("spawn_creature", "slag_spitter", player.global_position + Vector3(0, 0, -12))
	var hits: Array[float] = []
	c.struck.connect(func(s: Creature, _d: float) -> void: hits.append(s.global_position.distance_to(player.global_position)))
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 12000 and hits.is_empty():
		await tree.physics_frame
		player.vitals.health = 100.0
	if hits.is_empty():
		return "a slag spitter 12 m off never hit a pilot standing still"
	if hits[0] < float(c.def.reach) * Creatures.STRIKE_REACH + 1.0:
		return "the spitter only hit from %.1f m: it walked up instead of spitting" % hits[0]
	# Next throw: step aside once it lets fly.
	hits.clear()
	started = Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 12000 and c.state != Creature.State.WINDUP:
		await tree.physics_frame
		player.vitals.health = 100.0
	while Time.get_ticks_msec() - started < 12000 and c.state == Creature.State.WINDUP:
		await tree.physics_frame
	player.global_position += Vector3(4, 0, 0)
	await tree.create_timer(1.6).timeout
	c.queue_free()
	if not hits.is_empty():
		return "a glob hit a pilot who stepped 4 m aside as it flew"
	return ""


func _borer(main: Node, player: VoidPlayer, _gen: TerrainGen) -> String:
	var tree := main.get_tree()
	var c: Creature = main.call("spawn_creature", "dune_borer", player.global_position + Vector3(0, 0, -12))
	var hits: Array[int] = [0]
	c.struck.connect(func(_c: Creature, _d: float) -> void: hits[0] += 1)
	var seen := {}
	var under_again := false
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 20000 and not under_again:
		await tree.physics_frame
		player.vitals.health = 100.0
		seen[c.state] = true
		under_again = hits[0] > 0 and c.state == Creature.State.BURROW
	c.queue_free()
	if not seen.has(Creature.State.BURROW):
		return "a dune borer never tunnelled"
	if not seen.has(Creature.State.EMERGE):
		return "a dune borer never surfaced"
	if hits[0] == 0:
		return "a dune borer never struck"
	if not under_again:
		return "a dune borer stayed up after striking"
	return await _borer_fought(main, player)


## v14 PT10: a pilot who stands and swings at a borer as it heaves up still gets struck: it surfaces well
## inside its strike's reach, so the blows' knockback no longer leaves the strike it winds up from there short.
func _borer_fought(main: Node, player: VoidPlayer) -> String:
	var tree := main.get_tree()
	var c: Creature = main.call("spawn_creature", "dune_borer", player.global_position + Vector3(0, 0, -12))
	var hits: Array[int] = [0]
	c.struck.connect(func(_c: Creature, _d: float) -> void: hits[0] += 1)
	var was := c.state
	var from_surface := false
	var surfaced := 0
	var whiffs := 0
	var swings := 0
	for i in 1200:
		await tree.physics_frame
		player.vitals.health = 100.0
		player.vitals.stamina = 100.0
		c.hp = c.max_hp
		if c.state != was:
			if c.state == Creature.State.WINDUP:
				from_surface = was == Creature.State.EMERGE
				surfaced += 1 if from_surface else 0
			elif was == Creature.State.WINDUP and c.state == Creature.State.RECOVER and from_surface:
				whiffs += 1 if hits[0] == 0 else 0
				break
			was = c.state
		if c.state != Creature.State.BURROW:
			var cam: Camera3D = player.get("camera")
			var d := (c.global_position + Vector3(0, 0.4, 0) - cam.global_position).normalized()
			player.view_yaw = atan2(-d.x, -d.z)
			player.view_pitch = asin(clampf(d.y, -1.0, 1.0))
			if Vector2(c.global_position.x - player.global_position.x, c.global_position.z - player.global_position.z).length() < 3.0 and float(player.get("_swing_cooldown")) <= 0.0:
				player.call("_try_swing")
				swings += 1
	c.queue_free()
	if surfaced == 0:
		return "a fought dune borer never wound up from where it surfaced (%d swings)" % swings
	if whiffs > 0:
		return "a dune borer that surfaced beside a pilot swinging at it (%d swings) struck short" % swings
	return ""


func _pack(main: Node, player: VoidPlayer, _gen: TerrainGen) -> String:
	var tree := main.get_tree()
	var pack: Array[Creature] = main.call("spawn_band", "cinder_hound", player.global_position + Vector3(0, 0, -18), 3)
	# Only the first can see you; the others are woken by it or not at all.
	for i in range(1, pack.size()):
		pack[i].sight_scale = 0.05
	var woke := false
	for i in 120:
		await tree.physics_frame
		player.vitals.health = 100.0
		if pack.all(func(h: Creature) -> bool: return h.state != Creature.State.WANDER):
			woke = true
			break
	var states := pack.map(func(h: Creature) -> int: return h.state)
	for h in pack:
		h.queue_free()
	if not woke:
		return "one hound saw you and its pack slept on: %s" % [states]
	return ""


func _thief(main: Node, player: VoidPlayer, gen: TerrainGen) -> String:
	var tree := main.get_tree()
	# No wild thief gets there first.
	main.set("_spawn_timer", 1.0e9)
	for w: Creature in (main.get("creatures") as Array).duplicate():
		w.queue_free()
	await tree.physics_frame
	var at := player.global_position + Vector3(0, 0, 50)
	main.call("_add_cache", at, {"iron_ore": 5, "stone": 9})
	var caches: Array = main.get("caches")
	var pack: Cache = caches[caches.size() - 1]
	var c: Creature = main.call("spawn_creature", "rag_scuttler", at + Vector3(20, 0, 0))
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 15000 and c.carried.is_empty():
		await tree.physics_frame
	if c.carried != {"stone": 9}:
		return "a scuttler 20 m from a dropped pack carried off %s" % [c.carried]
	if pack.items != {"iron_ore": 5}:
		return "the pack still holds %s after the theft" % [pack.items]
	await tree.create_timer(1.0).timeout
	var where := c.global_position
	var before: int = caches.size()
	c.take_hit(1000.0, where + Vector3(1, 0, 0), 1.0)
	await tree.physics_frame
	if caches.size() != before + 1 or (caches[caches.size() - 1] as Cache).items != {"stone": 9}:
		return "a scuttler killed didn't drop the stone it stole where it fell"
	if Vector2((caches[caches.size() - 1] as Cache).position.x - where.x, (caches[caches.size() - 1] as Cache).position.z - where.z).length() > 1.0:
		return "the stolen stone fell far from the scuttler"
	for k: Node in caches:
		k.queue_free()
	caches.clear()
	player.global_position = Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	return ""


func _dressing(main: Node, player: VoidPlayer, _gen: TerrainGen) -> String:
	var tree := main.get_tree()
	var wears := {"dune_borer": "borer_auger", "frost_borer": "borer_ridge", "rag_scuttler": "scuttler_bundle", "slag_spitter": "spitter_sac",
		"spore_spitter": "spitter_sac", "hulk_sentry": "sentry_turret", "cinder_hound": "hound_spines", "rime_howler": "hound_spines"}
	for kind: String in wears:
		var c: Creature = main.call("spawn_creature", kind, player.global_position + Vector3(0, 0, -30))
		await tree.physics_frame
		var part: Mesh = Creature._models[wears[kind]]
		if not c.find_children("*", "MeshInstance3D", true, false).any(func(m: MeshInstance3D) -> bool: return m.mesh == part):
			return "a %s doesn't wear its %s" % [kind, wears[kind]]
		c.queue_free()
	return ""
