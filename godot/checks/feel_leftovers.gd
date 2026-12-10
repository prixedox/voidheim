## The feel round's leftovers in the real game (P2, P3, P5, I8): a pilot lying down breathes (its pose
## swells off the bed) and in time turns onto a side; a floating copy of another player hangs loose as told
## by its state; the jet's plume is ragged with a flickering glow; a spitter's glob and a borer's dive each
## make their sound. Fails with any of them switched off.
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
	var problem: String = await _sleeper(main)
	if problem != "":
		return problem
	problem = await _floater(main)
	if problem != "":
		return problem
	problem = _flame()
	if problem != "":
		return problem
	return await _sounds(main, player)


## A rig laid down breathes: its pose swells off the bed within a breath, and the roll the pure sleep
## motion asks for changes once a sleeper has lain a turn's length.
func _sleeper(main: Node) -> String:
	var tree := main.get_tree()
	var rig := PilotRig.new()
	main.add_child(rig)
	rig.global_position = (main.get("player") as Node3D).global_position + Vector3(3, 0, 0)
	await tree.create_timer(0.3).timeout
	rig.settle("lie")
	var pose := rig.get("_pose") as Node3D
	var swelled := 0.0
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < int(IdleMotion.SLEEP_BREATH * 2000.0):
		await tree.process_frame
		swelled = maxf(swelled, absf(pose.transform.basis.y.length() - 1.0))
	rig.queue_free()
	if swelled < IdleMotion.BREATH_SWELL * 0.2:
		return "a sleeper never breathed (swell %.4f)" % swelled
	var turned := false
	for k in 6:
		var t := IdleMotion.TURN_EVERY * (k + 1) + IdleMotion.TURN_SECONDS + 0.5
		if absf(IdleMotion.sleep_roll(t, 7) - IdleMotion.sleep_roll(t - IdleMotion.TURN_EVERY, 7)) > 0.1:
			turned = true
	if not turned:
		return "a sleeper never turned over"
	return ""


## Another player's state saying it floats turns its copy: the copy leans away from upright.
func _floater(main: Node) -> String:
	var tree := main.get_tree()
	var rig := PilotRig.new()
	main.add_child(rig)
	rig.global_position = (main.get("player") as Node3D).global_position + Vector3(-3, 2, 0)
	await tree.create_timer(0.3).timeout
	# As main applies a peer's state (Net.others) to its copy.
	var st := {"float": true, "drift": 6.0}
	rig.floating = bool(st.get("float", false))
	rig.drift_ahead = float(st.get("drift", 0.0))
	await tree.create_timer(1.5).timeout
	var pose := rig.get("_pose") as Node3D
	var tilt := pose.transform.basis.y.angle_to(Vector3.UP)
	rig.queue_free()
	if tilt < 0.1:
		return "a floating copy stood upright (tilt %.3f)" % tilt
	if not Net.valid_drift(6.0) or Net.valid_drift(INF) or Net.valid_drift(Net.MAX_DRIFT + 1.0):
		return "a peer's drift isn't checked"
	return ""


## The jet's flame: a thruster's streaked, flickering tongue (v14 S6, once puffs), and a glow that flickers.
func _flame() -> String:
	var p := Effects.flame()
	var cone := p.get_node_or_null("Cone") as MeshInstance3D
	var ok := cone != null and p.has_node("Glow") and (cone.mesh.surface_get_material(0) as ShaderMaterial).shader == preload("res://game/ships/flame.gdshader")
	var glows := []
	var lengths := []
	for t: float in [0.0, 0.05, 0.11, 0.17]:
		Effects.aim_flame(p, Vector3.DOWN, t)
		glows.append((p.get_node("Glow") as OmniLight3D).light_energy)
		lengths.append(p.basis.y.length())
	p.free()
	if not ok:
		return "the jet's flame isn't a thruster's flame"
	if glows.max() - glows.min() < 0.05:
		return "the jet's glow never flickers: %s" % [glows]
	if lengths.max() - lengths.min() < 0.02:
		return "the jet's flame never flickers: %s" % [lengths]
	return ""


## A spitter throws a glob with a sound, and a borer diving under the ground churns grit.
func _sounds(main: Node, player: VoidPlayer) -> String:
	var tree := main.get_tree()
	var heard := {}
	for kind: String in ["grit_spitter", "drift_borer"]:
		var c: Creature = main.call("spawn_creature", kind, player.global_position + Vector3(0, 0, -10))
		c.sounded.connect(func(sound: String, _at: Vector3) -> void: heard[sound] = true)
		var started := Time.get_ticks_msec()
		var want := "glob_spit" if kind == "grit_spitter" else "dig"
		while Time.get_ticks_msec() - started < 25000 and not heard.has(want):
			await tree.physics_frame
			player.vitals.health = 1e6
		if is_instance_valid(c):
			c.queue_free()
		await tree.create_timer(0.3).timeout
		if not heard.has(want):
			return "the %s never made its %s sound (heard %s)" % [kind, want, heard.keys()]
	return ""
