## The edge is a decision in the real game (v13 W4): walking out past the pod's mint line chimes once and
## pulses the spare-metres readout; walking about inside the air does neither.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var pod: Node3D = main.get("pod")
	var hud: Hud = main.get("hud")
	var audio: Audio = main.get("audio")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var chimes := int(audio.heard.get("edge", 0))
	var pulses := hud.pulses
	for d: float in [3.0, 8.0, 12.0]:
		_stand(player, gen, pod.global_position + Vector3(d, 0, 0))
		await tree.create_timer(0.2).timeout
	if int(audio.heard.get("edge", 0)) != chimes or hud.pulses != pulses:
		return "walking about inside the pod's air chimed or pulsed"
	_stand(player, gen, pod.global_position + Vector3(Breath.SPOT_RADIUS + 3.0, 0, 0))
	await tree.create_timer(0.3).timeout
	if int(audio.heard.get("edge", 0)) != chimes + 1:
		return "stepping out past the air's edge chimed %d times" % (int(audio.heard.get("edge", 0)) - chimes)
	if hud.pulses != pulses + 1:
		return "stepping out past the air's edge didn't pulse the spare metres"
	_stand(player, gen, pod.global_position + Vector3(Breath.SPOT_RADIUS + 8.0, 0, 0))
	await tree.create_timer(0.3).timeout
	if int(audio.heard.get("edge", 0)) != chimes + 1:
		return "walking on out in the grey chimed again"
	return ""


func _stand(player: VoidPlayer, gen: TerrainGen, at: Vector3) -> void:
	player.global_position = Vector3(at.x, gen.height(at.x, at.z) + 0.3, at.z)
