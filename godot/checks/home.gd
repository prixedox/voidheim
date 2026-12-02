## Home feels like home in the real game (v13 W3): in the pod's air the HUD quietens and the view warms;
## out on the plain both come back.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var pod: Node3D = main.get("pod")
	var hud: Hud = main.get("hud")
	var fx: BreathFx = main.get("breath_fx")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.global_position = pod.global_position + Vector3(1.5, 0.3, 0)
	await tree.create_timer(Breath.HOME_IN + 0.5).timeout
	var warm := float((fx.material_override as ShaderMaterial).get_shader_parameter("home"))
	if float(main.get("home")) < 0.99 or warm < 0.99:
		return "in the pod's air the pilot isn't at home (%.2f, view %.2f)" % [float(main.get("home")), warm]
	if hud.quiet_alpha() > 1.0 - Breath.HOME_HUD_FADE + 0.01:
		return "the HUD doesn't quieten at home (%.2f)" % hud.quiet_alpha()
	var away := pod.global_position + Vector3(60, 0, 0)
	player.global_position = Vector3(away.x, gen.height(away.x, away.z) + 0.3, away.z)
	await tree.create_timer(Breath.HOME_OUT + 0.4).timeout
	if float(main.get("home")) > 0.01 or hud.quiet_alpha() < 0.99:
		return "out on the plain the home feeling stays (%.2f, HUD %.2f)" % [float(main.get("home")), hud.quiet_alpha()]
	return ""
