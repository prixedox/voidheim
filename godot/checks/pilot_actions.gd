## The pilot's everyday actions in the real game: eating, drinking, crafting and planting play their
## moves and send them to other players; E on a chair sits you on its seat, sleeping lies you on the bed
## with your head on the pillow, and moving gets you up where you stood.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var base: Base = main.get("base")
	var sky: SkyCycle = main.get("sky")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var c := VoidBuild.cell_of(player.global_position + Vector3(12, 0, 0))
	var y := base.level_for("cell:%d:%d" % [c.x, c.y], main.call("_cell_ground", "cell:%d:%d" % [c.x, c.y]))
	for dx in 4:
		base.place("cell:%d:%d" % [c.x + dx, c.y], "floor", y)
		base.place("roof:%d:%d" % [c.x + dx, c.y], "roof", y)
		base.place("h:%d:%d" % [c.x + dx, c.y], "wall", y)
		base.place("h:%d:%d" % [c.x + dx, c.y + 1], "wall", y)
	base.place("v:%d:%d" % [c.x, c.y], "wall", y)
	base.place("v:%d:%d" % [c.x + 4, c.y], "wall", y)
	var bed := "device:%d:%d" % [c.x, c.y]
	var chair := "device:%d:%d" % [c.x + 1, c.y]
	var planter := "device:%d:%d" % [c.x + 2, c.y]
	base.place(bed, "bed", y)
	base.place(chair, "chair", y)
	base.place(planter, "planter", y)
	base.place("device:%d:%d" % [c.x + 3, c.y], "o2_generator", y)
	var room := VoidBuild.cell_centre(Vector2i(c.x + 1, c.y))
	player.global_position = Vector3(room.x, y + 0.2, room.y + 0.7)
	await tree.create_timer(0.5).timeout

	player.inventory = Inventory.merge(player.inventory, {"ration": 1, "steady": 1, "plate": 1, "silica": 2, "lichen_spores": 1})
	var why := await _acted(tree, player, func() -> void: player.eat(), "eat")
	if why != "":
		return why
	why = await _acted(tree, player, func() -> void: main.call("_on_drink", "steady"), "drink")
	if why != "":
		return why
	why = await _acted(tree, player, func() -> void: main.call("_on_craft", "suit_patch"), "work")
	if why != "":
		return why
	var panel: ChoicePanel = main.get("choices")
	main.call("_use_planter", planter)
	if not panel.visible:
		return "the planter offered no seeds"
	why = await _acted(tree, player, func() -> void: panel.picked.emit("plant:lichen_spores"), "kneel")
	panel.close()
	if why != "":
		return why
	var to := (base.get("_nodes")[planter] as Node3D).global_position - player.global_position
	var facing := Vector2(sin(player.rig.rotation.y), cos(player.rig.rotation.y))
	if facing.dot(Vector2(to.x, to.z).normalized()) < 0.9:
		return "planting, the pilot kneels facing away from the planter"
	for mv: String in ["eat", "drink", "work", "kneel", "sit", "lie", "stand"]:
		if not Net.valid_move([mv, 1, 0, 0.0, 0.0]):
			return "co-op won't carry the move %s" % mv

	# Sitting: the hips land on the seat, facing the way the chair faces.
	var stood := player.global_position
	main.call("_use_chair", chair)
	await tree.create_timer(1.5).timeout
	var cn := base.get("_nodes")[chair] as Node3D
	var hips := cn.to_local(_hips(player))
	if player.seated != "sit" or player.rig.resting() != "sit" or player.move.name != "sit":
		return "E on a chair didn't sit you (seated %s, shown %s)" % [player.seated, player.rig.resting()]
	if Vector2(hips.x, hips.z).length() > 0.15 or absf(hips.y - 0.6) > 0.15:
		return "sitting, the hips are at %s in the chair's frame, not on its seat" % hips
	await tree.create_timer(1.0).timeout
	if player.global_position.distance_to(cn.to_global(main.get("CHAIR_SEAT"))) > 0.05:
		return "a sitter slid off the chair to %s" % player.global_position
	main.call("interact")
	await tree.create_timer(0.3).timeout
	if player.seated != "" or player.global_position.distance_to(stood) > 0.3:
		return "E on the chair again didn't stand you up where you stood (%s, %.2f m off)" % [player.seated, player.global_position.distance_to(stood)]

	# Sleeping: lying on the mattress with the head toward the headboard (the bed's -z); a step gets you up.
	sky.time = SkyCycle.DAY_SECONDS * 4.0
	await tree.create_timer(0.3).timeout
	main.call("_use_bed", bed)
	await tree.create_timer(1.5).timeout
	if player.seated != "lie" or player.rig.resting() != "lie":
		return "sleeping didn't lie you on the bed (seated %s, shown %s, slept to %s)" % [player.seated, player.rig.resting(), sky.time]
	var bn := base.get("_nodes")[bed] as Node3D
	hips = bn.to_local(_hips(player))
	var head := bn.to_local(_bone(player, BodyParts.Bone.HEAD))
	if absf(hips.x) > 0.25 or absf(hips.z) > 0.6 or hips.y < 0.45 or hips.y > 0.85:
		return "lying, the hips are at %s in the bed's frame, not on the mattress" % hips
	if head.z > -0.4 or head.z < -1.0 or head.y < 0.5:
		return "lying, the head is at %s in the bed's frame, not on the pillow" % head
	Input.action_press("move_forward")
	await tree.create_timer(0.4).timeout
	Input.action_release("move_forward")
	if player.seated != "" or player.move.name != "stand":
		return "moving didn't get you out of bed (%s)" % player.seated
	await tree.create_timer(1.5).timeout
	if player.rig.resting() != "":
		return "out of bed, the body still shows %s" % player.rig.resting()
	return ""


## Do `what`, then check action `name` plays and is sent as your move.
func _acted(tree: SceneTree, player: VoidPlayer, what: Callable, name: String) -> String:
	await tree.create_timer(VoidPlayer.ACT_SECONDS.values().max() + 0.3).timeout
	what.call()
	await tree.process_frame
	if player.rig.acting() != name:
		return "%s didn't play (playing %s)" % [name, player.rig.acting()]
	if player.move.name != name:
		return "%s wasn't sent to other players (sent %s)" % [name, player.move.name]
	# v14 V3: eating and drinking put the tool away; other acts keep it in hand.
	await tree.process_frame
	if player.rig.tool_socket.visible == PilotRig.HANDS_FREE.has(name):
		return "%s: the held tool is %s" % [name, "still in hand" if player.rig.tool_socket.visible else "put away"]
	return ""


func _hips(player: VoidPlayer) -> Vector3:
	return _bone(player, BodyParts.Bone.PELVIS)


func _bone(player: VoidPlayer, bone: int) -> Vector3:
	var sk := (player.rig.get("_body") as BodyMesh).skeleton
	return sk.global_transform * sk.get_bone_global_pose(bone).origin
