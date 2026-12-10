## v14 S3: a shot that moves the pilot a few metres (sitting, lying, kneeling: onto furniture 6 m ahead) sees
## the pilot: the follow camera is snapped onto its new place with the pose (Shots.catch_up_view), not left
## easing from where the pilot stood when the shot is taken a couple of frames later.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	for shot: String in ["sitting", "lying", "kneeling"]:
		main.call("_pose_for_shot", shot)
		var lag := player.view.global_position.distance_to(player.global_position + Vector3.UP * player.view.target_height)
		if lag > Shots.CAMERA_SNAP:
			return "the %s shot's camera lags %.1f m behind the pilot" % [shot, lag]
	return ""
