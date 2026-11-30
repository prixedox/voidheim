## The jump jet in the real game: the fitted module shows on the HUD, and firing the jet lights a flame
## and its glow on the pack with a whoosh and the thruster's roar, which go out again after it.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var hud: Hud = main.get("hud")
	var audio: Audio = main.get("audio")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	if hud.module_text() != "":
		return "a module tag with none fitted: %s" % hud.module_text()
	player.inventory = {"jump_jet": 1}
	main.call("_on_fit", "jump_jet")
	await tree.process_frame
	await tree.process_frame
	if not hud.module_text().contains("JUMP JET"):
		return "no HUD tag for the fitted jet: '%s'" % hud.module_text()
	player.vitals.stamina = 100.0
	var whooshes := int(audio.heard.get("boost", 0))
	player.jet()
	await tree.process_frame
	await tree.process_frame
	var flame: CPUParticles3D = main.get("_jet")
	if flame == null or not flame.emitting or not (flame.get_node("Glow") as Node3D).visible:
		return "no flame on the pack while the jet fires"
	if flame.global_position.distance_to(player.global_position) > 2.0:
		return "the flame burns %s m from the pilot" % flame.global_position.distance_to(player.global_position)
	if int(audio.heard.get("boost", 0)) <= whooshes or audio.loop_now("thruster") < 0.5:
		return "the jet fired silently (thruster %s)" % audio.loop_now("thruster")
	await tree.create_timer(0.8).timeout
	if flame.emitting or audio.loop_now("thruster") > 0.1:
		return "the flame burns on after the jet (thruster %s)" % audio.loop_now("thruster")
	return ""
