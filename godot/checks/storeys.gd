## Upper storeys in the real game: a floor laid a storey up over a room sits a wall's height over the one
## below and roofs it; stairs from the ground floor climb into a stairwell, so both storeys are one room
## with air from one generator, and the pilot walks up them onto the upper floor. The co-op op refuses a
## floor over the stairwell, and the storey pieces are drawn with their models and stand solid.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var base: Base = main.get("base")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	# The way the camera looks, to the nearest grid direction: the stairs climb that way.
	var ahead := -player.camera.global_basis.z
	var dir := 0
	for i in 4:
		if Vector2(VoidBuild.DIRS[i]).dot(Vector2(ahead.x, ahead.z)) > Vector2(VoidBuild.DIRS[dir]).dot(Vector2(ahead.x, ahead.z)):
			dir = i
	var d := VoidBuild.DIRS[dir]
	var a := VoidBuild.cell_of(player.global_position) + d * 3
	var cells: Array[Vector2i] = [a, a + d, a + d * 2]
	var y := -INF
	for c in cells:
		y = maxf(y, main.call("_cell_ground", "cell:%d:%d" % [c.x, c.y]))
	y = ceilf(y * 4.0) / 4.0 + 0.05
	for c in cells:
		main.call("do_op", {"op": "place", "key": "cell:%d:%d" % [c.x, c.y], "kind": "floor", "y": y, "extra": {}})
	var upper := VoidBuild.at_level("cell:%d:%d" % [cells[2].x, cells[2].y], 1)
	var upper_y: float = base.level_for(upper, main.call("_cell_ground", upper))
	if absf(upper_y - (y + VoidBuild.WALL_HEIGHT)) > 0.01:
		return "a floor a storey up would sit at %.2f, not a wall's height over %.2f" % [upper_y, y]
	main.call("do_op", {"op": "place", "key": upper, "kind": "floor", "y": upper_y, "extra": {}})
	main.call("do_op", {"op": "place", "key": "stair:%d:%d" % [a.x, a.y], "kind": "stairs", "y": y, "extra": {"dir": dir}})
	if not base.pieces.has(upper) or not base.pieces.has("stair:%d:%d" % [a.x, a.y]):
		return "the upper floor or the stairs weren't built: %s" % [base.pieces.keys()]
	var well := VoidBuild.at_level("cell:%d:%d" % [cells[1].x, cells[1].y], 1)
	if main.call("validate_op", {"op": "place", "key": well, "kind": "floor", "y": upper_y, "extra": {}}, main.multiplayer.get_unique_id()) == "":
		return "the co-op op let a floor go over the stairwell"
	# Walls round the three cells on both storeys, a roof over the upper one, a generator downstairs.
	var edges := {}
	for c in cells:
		for e in VoidBuild.edges_of(c):
			edges[e] = int(edges.get(e, 0)) + 1
	for lv in 2:
		for e: String in edges:
			if edges[e] == 1:
				base.place(VoidBuild.at_level(e, lv), "wall", y + lv * VoidBuild.WALL_HEIGHT)
		for c in cells:
			if lv == 1:
				base.place(VoidBuild.at_level("roof:%d:%d" % [c.x, c.y], 1), "roof", y + VoidBuild.WALL_HEIGHT)
	base.place("device:%d:%d" % [cells[2].x, cells[2].y], "o2_generator", y)
	await tree.process_frame
	var up_at := Vector3(VoidBuild.cell_centre(cells[2]).x, upper_y + 0.1, VoidBuild.cell_centre(cells[2]).y)
	if not base.breathable(up_at):
		return "the upper floor has no air from the generator downstairs: rooms %s" % [base.rooms]
	if base.storey_at(up_at) != 1:
		return "standing on the upper floor reads as storey %d" % base.storey_at(up_at)
	# Aiming at the top of a wall lays a floor a storey up; a roof aimed at the same spot stays on its walls.
	var top := Vector3(up_at.x, y + VoidBuild.WALL_HEIGHT + 0.02, up_at.z)
	main.set("_build_kind", "floor")
	var floor_storey: int = main.call("_aim_storey", top)
	main.set("_build_kind", "roof")
	var roof_storey: int = main.call("_aim_storey", top)
	if floor_storey != 1 or roof_storey != 0:
		return "aiming at a wall's top picks storey %d for a floor and %d for a roof" % [floor_storey, roof_storey]
	# Walk up: from the stairs' foot, facing the way they climb.
	var foot := VoidBuild.cell_centre(a) - Vector2(d) * 0.5
	player.global_position = Vector3(foot.x, y + 0.6, foot.y)
	player.velocity = Vector3.ZERO
	player.view_yaw = atan2(-float(d.x), -float(d.y))
	player.view_pitch = 0.0
	await tree.create_timer(0.5).timeout
	Input.action_press("move_forward")
	await tree.create_timer(3.5).timeout
	Input.action_release("move_forward")
	await tree.create_timer(0.4).timeout
	var at := player.global_position
	if at.y < upper_y - 0.2 or VoidBuild.cell_of(at) != cells[2]:
		return "walking up the stairs ended at %s (cell %s, %.2f m over the ground floor), not on the upper floor" % [at, VoidBuild.cell_of(at), at.y - y]
	# Every storey piece has its model and its collision.
	for kind: String in ["stairs", "ramp", "beam", "roof_slope"]:
		var n := base.make_piece(VoidBuild.key_at(kind, Vector3(1.0, 0, 0.1), 1), kind, 0.0, false, 1)
		var ok := not n.find_children("*", "MeshInstance3D", true, false).is_empty() and not n.find_children("*", "CollisionShape3D", true, false).is_empty()
		n.free()
		if not ok:
			return "%s has no model or no collision" % kind
	return ""
