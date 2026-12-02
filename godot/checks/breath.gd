## Colour is air in the real game (v13): the grey-out pass rides the camera, knows where the pod's air is,
## and the colour bubble round the pilot shrinks as the suit's air runs down.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var fx: BreathFx = main.get("breath_fx")
	if fx == null or not fx.is_inside_tree() or fx.get_parent() != player.camera:
		return "no colour-is-air pass on the camera"
	await tree.create_timer(1.0).timeout
	var m := fx.material_override as ShaderMaterial
	if int(m.get_shader_parameter("spot_count")) < 1:
		return "the pass knows of no air spot (the pod's air at least)"
	var pod: Node3D = main.get("pod")
	var first: Vector4 = (m.get_shader_parameter("spots") as Array)[0]
	if Vector2(first.x, first.y).distance_to(Vector2(pod.global_position.x, pod.global_position.z)) > 1.0 and int(m.get_shader_parameter("spot_count")) == 1:
		return "the one air spot %s isn't the pod at %s" % [first, pod.global_position]
	# Walk out of the pod's air and let the suit run low: the bubble shrinks.
	var away := pod.global_position + Vector3(60, 0, 0)
	player.global_position = Vector3(away.x, gen.height(away.x, away.z) + 0.3, away.z)
	player.vitals.oxygen = player.vitals.max_oxygen
	await tree.create_timer(0.3).timeout
	var full := float(m.get_shader_parameter("suit_radius"))
	player.vitals.oxygen = player.vitals.max_oxygen * 0.1
	await tree.create_timer(0.3).timeout
	var low := float(m.get_shader_parameter("suit_radius"))
	player.vitals.oxygen = player.vitals.max_oxygen
	if not (low < full * 0.5):
		return "the colour bubble is %.2f m with 10%% air and %.2f m full" % [low, full]
	if float(m.get_shader_parameter("world")) > 0.05:
		return "a dead world already has %.2f of its colour" % float(m.get_shader_parameter("world"))
	return ""
