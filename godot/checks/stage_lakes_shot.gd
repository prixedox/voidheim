## The Lakes stage's shot shows its water (v14 U3): posed as `stage_lakes`, the view looks out over ground
## under the stage's water level, not over the dry basins by the pod.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	for i in 60:
		await tree.process_frame
	main.call("_pose_for_shot", "stage_lakes")
	await tree.process_frame
	var m := main as Main
	var level := float(Terraform.atmosphere(m.planet).water_level)
	var p := m.player
	var ahead := p.global_position + Vector3(-sin(p.view_yaw), 0, -cos(p.view_yaw)) * 25.0
	var h := m.terrain_gen.height(ahead.x, ahead.z)
	if h > level:
		return "25 m ahead of the Lakes shot the ground is %.1f m above the water" % (h - level)
	return ""
