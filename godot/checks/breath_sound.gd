## Breath you can hear in the real game (v13 W1): out of air with little left, the breathing quickens and a
## heartbeat comes in; back in the pod's air after the trip, a long exhale.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var pod: Node3D = main.get("pod")
	var audio: Audio = main.get("audio")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var away := pod.global_position + Vector3(70, 0, 0)
	player.global_position = Vector3(away.x, gen.height(away.x, away.z) + 0.3, away.z)
	player.vitals.oxygen = player.vitals.max_oxygen
	await tree.create_timer(0.5).timeout
	var calm_heart := audio.loop_now("heartbeat")
	var calm_rate := (audio.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer and (n as AudioStreamPlayer).stream == SoundBank.stream("breath"))[0] as AudioStreamPlayer).pitch_scale
	# About 15 s of air left, held there while the trip lasts.
	var low := player.vitals.drain(false) * 15.0
	for i in 18:
		player.vitals.oxygen = low
		await tree.create_timer(0.5).timeout
	var heart := audio.loop_now("heartbeat")
	var breath := audio.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer and (n as AudioStreamPlayer).stream == SoundBank.stream("breath"))[0] as AudioStreamPlayer
	if calm_heart > 0.01:
		return "a heartbeat (%.2f) with a full suit" % calm_heart
	if heart < 0.3:
		return "with 15 s of air the heartbeat is only %.2f" % heart
	if breath.pitch_scale < calm_rate + 0.5:
		return "with 15 s of air the breathing plays at %.2f, at rest full %.2f" % [breath.pitch_scale, calm_rate]
	var before := int(audio.heard.get("exhale", 0))
	player.global_position = pod.global_position + Vector3(1.5, 0.3, 0)
	player.vitals.oxygen = low
	await tree.create_timer(1.0).timeout
	player.vitals.oxygen = player.vitals.max_oxygen
	if int(audio.heard.get("exhale", 0)) <= before:
		return "no exhale coming back into the pod's air after a trip out"
	if audio.loop_now("heartbeat") > 0.01:
		return "the heartbeat (%.2f) goes on in the pod's air" % audio.loop_now("heartbeat")
	return ""
