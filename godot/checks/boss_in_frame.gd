## The boss shots show the boss (v14 V2): posed far from the pod, the capture's first frame looks at the Rift
## Queen from where the pilot stands, not from the start (the follow camera caught up, Shots.catch_up_view).
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var m := main as Main
	for i in 200:
		await tree.process_frame
	for shot: String in ["boss", "boss_slam"]:
		m.call("_pose_for_shot", shot)
		# The capture reads the frame drawn right after the pose: the camera hasn't run since.
		var cam := m.get_viewport().get_camera_3d()
		var at := m.boss.global_position + Vector3.UP * 1.5
		var size := m.get_viewport().get_visible_rect().size
		var on := cam.unproject_position(at)
		var far := cam.global_position.distance_to(at)
		if cam.is_position_behind(at) or on.x < 0 or on.y < 0 or on.x > size.x or on.y > size.y or far > 30.0:
			return "%s: the queen isn't in frame (camera %.0f m off, at %s on a %s screen)" % [shot, far, on, size]
		print("%s: the queen %.1f m off at %s" % [shot, far, on])
		m.boss.queue_free()
		m.boss = null
		for b in m.find_children("*", "BossBrain", false, false):
			b.queue_free()
		await tree.process_frame
	return ""
