## The pilot in the real game is the suited model on the shared engine's skeleton, moved by its BodyMesh:
## it carries the engine's 17 bones, walking swings its legs, a dodge and a patch play the engine's moves,
## a blow jolts the body away from where it came, and a collapse lays it down until it rises.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var body := player.rig.find_children("*", "BodyMesh", false, false)
	if body.size() != 1:
		return "the pilot has %d engine bodies, expected one" % body.size()
	var mesh: BodyMesh = body[0]
	if mesh.skeleton.get_bone_count() != BodyParts.Bone.size():
		return "the pilot's skeleton has %d bones, not the engine's %d" % [mesh.skeleton.get_bone_count(), BodyParts.Bone.size()]
	var thigh := mesh.skeleton.find_bone("L_Thigh")
	var still := mesh.skeleton.get_bone_pose_rotation(thigh)
	Input.action_press("move_forward")
	await tree.create_timer(1.0).timeout
	var swing := 0.0
	for i in 30:
		await tree.process_frame
		swing = maxf(swing, mesh.skeleton.get_bone_pose_rotation(thigh).angle_to(still))
	Input.action_release("move_forward")
	if swing < 0.3:
		return "running swung the left thigh only %.2f rad" % swing
	await tree.create_timer(0.5).timeout
	if not player.try_dodge():
		return "the pilot couldn't dodge (stamina %.0f)" % player.vitals.stamina
	await tree.process_frame
	if not mesh.is_dodging():
		return "a dodge didn't play the engine's dodge move"
	await tree.create_timer(1.0).timeout
	player.vitals.breach = 1
	player.inventory = Inventory.add(player.inventory, "suit_patch", 1)
	if not player.start_patch():
		return "the pilot couldn't start a patch"
	await tree.process_frame
	if not mesh.is_patching():
		return "patching didn't play the engine's patch move"
	await tree.create_timer(2.0).timeout
	var head := mesh.skeleton.find_bone("Head")
	for side: float in [1.0, -1.0]:
		var from := player.rig.global_position + player.rig.global_basis.z * side * 2.0 + Vector3(0, 1.2, 0)
		var rest := mesh.skeleton.global_transform * mesh.skeleton.get_bone_global_pose(head).origin
		player.rig.flinch(from)
		var moved := Vector3.ZERO
		for i in 12:
			await tree.process_frame
			var now := mesh.skeleton.global_transform * mesh.skeleton.get_bone_global_pose(head).origin - rest
			if now.length() > moved.length():
				moved = now
		var away := (rest - from) * Vector3(1, 0, 1)
		if moved.dot(away.normalized()) < 0.02:
			return "a blow from %s of the pilot jolted its head %.3f m away from it" % ["behind" if side > 0.0 else "ahead", moved.dot(away.normalized())]
		await tree.create_timer(0.8).timeout
	player.rig.collapse()
	await tree.create_timer(1.5).timeout
	if not mesh.is_down():
		return "a collapse left the pilot standing"
	player.rig.rise()
	await tree.process_frame
	if mesh.is_down():
		return "rising left the pilot lying down"
	return ""
