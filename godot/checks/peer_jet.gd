## Another pilot's jump jet burns on your screen (v14 K1): their state says their jet burns, and their copy
## shows the flame and its glow at its pack, with the thruster's roar near; it goes out when theirs does.
extends RefCounted

const PEER := 9001


func run(main: Node) -> String:
	var tree := main.get_tree()
	var m := main as Main
	for i in 600:
		await tree.process_frame
		if m.player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var at := m.player.global_position + Vector3(4, 2, 0)
	var st := {"pos": at, "yaw": 0.0, "loop": 0, "air": true, "body": m.save.body, "mv": ["", 0, 0, 0.0, 0.0], "guard": false,
		"lamp": false, "shield": "", "suit": "", "float": false, "drift": 0.0, "jet": true}
	Net.others[PEER] = st
	for i in 10:
		await tree.process_frame
	var jets: Dictionary = main.get("_puppet_jets")
	var flame: Node3D = jets.get(PEER)
	var out := ""
	if flame == null or not flame.visible or not (flame.get_node("Glow") as Node3D).visible:
		out = "their jet burns with no flame on their copy"
	elif flame.global_position.distance_to(at) > 2.0:
		out = "their flame burns %.1f m from their copy" % flame.global_position.distance_to(at)
	elif m.audio.loop_now("thruster") < 0.3:
		out = "their jet burns 4 m off without a roar (%.2f)" % m.audio.loop_now("thruster")
	else:
		st["jet"] = false
		for i in 5:
			await tree.process_frame
		if flame.visible:
			out = "their flame burns on after their jet"
	Net.others.erase(PEER)
	await tree.process_frame
	return out
