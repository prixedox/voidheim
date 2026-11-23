## The view trails a step as Come Up's FollowCamera does, but snaps across a teleport instead of sweeping.
## The view moves in _process, so the check waits on drawn frames, not physics steps.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var pivot: Node3D = player.get("_yaw_pivot")
	var ground := gen.height(80.0, 40.0)
	player.global_position = Vector3(80, ground + 0.1, 40)
	# A teleport onto ground whose collision isn't built yet pauses the pilot until it is.
	await tree.process_frame
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	await tree.process_frame
	var head := player.global_position + Vector3.UP * FollowCamera.TARGET_HEIGHT
	if pivot.global_position.distance_to(head) > 0.5:
		return "after a teleport the view is %.1f m from the pilot" % pivot.global_position.distance_to(head)
	await tree.create_timer(0.5).timeout
	player.global_position += Vector3(1.5, 0, 0)
	await tree.process_frame
	head = player.global_position + Vector3.UP * FollowCamera.TARGET_HEIGHT
	var lag := pivot.global_position.distance_to(head)
	if lag < 0.3:
		return "the view kept up with a 1.5 m step at once (%.2f m behind), no trail" % lag
	await tree.create_timer(1.0).timeout
	head = player.global_position + Vector3.UP * FollowCamera.TARGET_HEIGHT
	if pivot.global_position.distance_to(head) > 0.1:
		return "the view never caught up: %.2f m behind" % pivot.global_position.distance_to(head)
	return ""
