## Blows land with weight, in the real game: a light blow nudges and zooms the view a touch, a heavy one
## more and freezes the frame longer; a light blow on plates clangs; a kill thumps and slows the world a
## beat before it runs on.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var audio: Audio = main.get("audio")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.global_position = Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	player.vitals.health = 1e6
	player.inventory = {"hand_drill": 1, "iron_blade": 1}
	player.view_yaw = 0.0
	await tree.create_timer(0.5).timeout
	var s: Creature = main.call("spawn_creature", "stalker", player.global_position + Vector3(0, 0, -2.4))
	s.process_mode = Node.PROCESS_MODE_DISABLED
	s.hp = 1e6
	s.max_hp = 1e6
	await tree.physics_frame
	var clangs := int(audio.heard.get("hit_plate", 0))
	main.call("_on_swung", player.camera.global_position, -player.camera.global_basis.z, false, 0)
	var light: float = player.view.get("_fov_kick")
	if light <= 0.0:
		return "a light blow didn't kick the view"
	if int(audio.heard.get("hit_plate", 0)) <= clangs:
		return "a light blow on plates didn't clang"
	await tree.create_timer(0.6, true, false, true).timeout
	main.call("_on_swung", player.camera.global_position, -player.camera.global_basis.z, true, 0)
	var heavy: float = player.view.get("_fov_kick")
	if heavy <= light:
		return "a heavy blow kicked the view %.2f, no more than a light one's %.2f" % [heavy, light]
	var stop_started := Time.get_ticks_msec()
	while Engine.time_scale < 1.0:
		await tree.process_frame
	var stopped := (Time.get_ticks_msec() - stop_started) / 1000.0
	if stopped < VoidCombat.HEAVY_HIT_STOP * 0.8:
		return "a heavy blow froze the frame only %.3f s" % stopped
	await tree.create_timer(0.5, true, false, true).timeout
	if player.view.get("_fov_kick") > 0.5:
		return "the view's kick never sprang back: %.2f" % player.view.get("_fov_kick")
	var crawler: Creature = main.call("spawn_creature", "crawler", player.global_position + Vector3(2, 0, -2))
	await tree.physics_frame
	var kills := int(audio.heard.get("kill", 0))
	crawler.take_hit(100000.0, player.global_position, 1.0)
	if int(audio.heard.get("kill", 0)) <= kills:
		return "a kill made no thump"
	if not is_equal_approx(Engine.time_scale, VoidCombat.KILL_SLOW):
		return "a kill ran the world at %.2f, not %.2f" % [Engine.time_scale, VoidCombat.KILL_SLOW]
	await tree.create_timer(VoidCombat.KILL_SLOW_S + 0.1, true, false, true).timeout
	if Engine.time_scale != 1.0:
		return "the kill's slow-down never ended"
	return ""
