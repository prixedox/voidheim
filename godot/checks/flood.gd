## The finale floods with colour in the real game (v13 X3): the world turning breathable doesn't switch its
## colour on; a spot runs out from the pod to the horizon, and the whole world is in colour only after it.
## v14 Y2: it sounds as it goes (the "flood" sound).
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var fx: BreathFx = main.get("breath_fx")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var at := 0
	for i in Terraform.STAGES.size():
		if Terraform.STAGES[i][0] == "breathable":
			at = i
	var ti: float = Terraform.STAGES[at][2]
	var floods := int(main.get("floods"))
	var audio: Audio = main.get("audio")
	var heard := int(audio.heard.get("flood", 0))
	main.set("planet", {"heat": ti * 0.99, "pressure": 0.0, "oxygen": 0.0, "biomass": 0.0})
	await tree.process_frame
	main.set("planet", {"heat": ti * 1.01, "pressure": 0.0, "oxygen": 0.0, "biomass": 0.0})
	for i in 3:
		await tree.process_frame
	if int(main.get("floods")) != floods + 1:
		return "the air turning breathable began no flood (stage %d)" % Terraform.stage_index(main.get("planet"))
	if int(audio.heard.get("flood", 0)) != heard + 1:
		return "the flood began without its sound"
	var world: float = fx.material_override.get_shader_parameter("world")
	if world >= 1.0:
		return "the world went over to colour at once, with no flood"
	await tree.create_timer(Breath.FLOOD_SECONDS * 0.5).timeout
	var widest := 0.0
	for s: Vector4 in fx.material_override.get_shader_parameter("spots"):
		widest = maxf(widest, s.z)
	if widest < Breath.FLOOD_REACH * 0.2:
		return "half way through, the flood reaches only %.0f m" % widest
	await tree.create_timer(Breath.FLOOD_SECONDS * 0.6 + 0.5).timeout
	world = fx.material_override.get_shader_parameter("world")
	if world < 1.0:
		return "after the flood the world is still %.2f in colour" % world
	return ""
