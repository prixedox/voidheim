## The pilot in the real game is the suited model on the shared engine's skeleton, moved by its BodyMesh:
## it carries the engine's 17 bones, walking swings its legs, and a collapse lays it down until it rises.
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
	player.rig.collapse()
	await tree.create_timer(1.5).timeout
	if not mesh.is_down():
		return "a collapse left the pilot standing"
	player.rig.rise()
	await tree.process_frame
	if mesh.is_down():
		return "rising left the pilot lying down"
	return ""
