## Footsteps by what's underfoot in the real game: walking on bare ground sounds of dirt, onto a base floor
## of metal.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var base: Base = main.get("base")
	var audio: Audio = main.get("audio")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var start := player.global_position + Vector3(-30, 0, 30)
	player.global_position = Vector3(start.x, gen.height(start.x, start.z) + 0.3, start.z)
	await tree.create_timer(0.5).timeout
	var heard := await _walk(tree, audio, 1.5)
	if not heard.has(&"step_dirt"):
		return "walking on bare ground sounded of %s, not dirt" % [heard]
	# A strip of floor ahead; walk onto it.
	player.view_yaw = 0.0
	var c := VoidBuild.cell_of(player.global_position)
	for k in range(0, 6):
		var key := "cell:%d:%d" % [c.x, c.y - k]
		base.place(key, "floor", base.level_for(key, main.call("_cell_ground", key)))
	var floor_at := VoidBuild.cell_centre(Vector2i(c.x, c.y - 2))
	player.global_position = Vector3(floor_at.x, float(base.pieces["cell:%d:%d" % [c.x, c.y - 2]].y) + 0.3, floor_at.y)
	await tree.create_timer(0.3).timeout
	var on_floor: StringName = main.call("footing", player.global_position)
	if on_floor != &"metal":
		return "standing on a base floor counts as %s" % on_floor
	heard = await _walk(tree, audio, 1.2)
	if not heard.has(&"step_metal"):
		return "walking on a base floor sounded of %s, not metal" % [heard]
	return ""


## Walk forward for `seconds`, gathering the footstep sounds heard.
func _walk(tree: SceneTree, audio: Audio, seconds: float) -> Dictionary:
	var heard := {}
	Input.action_press("move_forward")
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await tree.process_frame
		for s: StringName in audio.sounding():
			if String(s).begins_with("step_"):
				heard[s] = true
	Input.action_release("move_forward")
	return heard
