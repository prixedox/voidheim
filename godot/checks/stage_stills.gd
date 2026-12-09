## v14 Z3: the journal's stage stills are posed where the stage shows: the Lakes still on a shore with the
## water just ahead, the Trees still on dry ground over grown tree spreaders (and never under the water).
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var m := main as Main
	var player: VoidPlayer = m.player
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	Shots.pose(m, "card_lakes")
	await tree.process_frame
	var level := float(Terraform.atmosphere(m.planet).water_level)
	var at := player.global_position
	if at.y < level:
		return "the Lakes still stands under the water"
	var wet := false
	var ahead := Vector3(sin(player.view_yaw), 0, cos(player.view_yaw)) * -1.0
	for d in range(5, 60, 5):
		var p := at + ahead * d
		if m.terrain_gen.height(p.x, p.z) < level:
			wet = true
	if not wet:
		return "no water ahead in the Lakes still"
	Shots.pose(m, "card_trees")
	await tree.process_frame
	level = float(Terraform.atmosphere(m.planet).water_level)
	if player.global_position.y < level + 0.5:
		return "the Trees still stands under the water"
	var grown := m.life_sources().filter(func(s: Dictionary) -> bool: return s.kind == "tree_spreader" and Flora.reach(s.kind, float(s.age), m.planet) >= float(Flora.SOURCES.tree_spreader.reach) * 0.9)
	if grown.is_empty():
		return "nothing grown stands in the Trees still"
	return ""
