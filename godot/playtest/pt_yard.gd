## Run (not part of verify): godot --headless --path godot -- --check=../playtest/pt_yard (under xvfb-run for the two views)
## Playtest round: the build yard. Every piece in VoidBuild.PIECES placed through the real op (validate_op,
## then do_op) on open ground away from the pod, one per spot in rows, the pilot walked beside each; what's
## refused and why goes to /tmp/outhold-playtest/yard.txt, and (in a window) two views of the yard to yard_a/b.png.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	DirAccess.make_dir_recursive_absolute("/tmp/outhold-playtest")
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var base: Node = main.get("base")
	var kinds: Array = VoidBuild.PIECES.keys()
	var out := PackedStringArray()
	var origin := Vector2i(30, 30)
	var per_row := 9
	var placed := 0
	for i in kinds.size():
		var kind: String = kinds[i]
		var cell := origin + Vector2i((i % per_row) * 4, (i / per_row) * 4)
		var mid := VoidBuild.cell_centre(cell)
		var place: String = VoidBuild.PIECES[kind].place
		# A floor first under what stands on one (stairs, devices up a storey need theirs anyway).
		if place == "stair":
			for sc in VoidBuild.stair_cells(VoidBuild.key_at(kind, Vector3(mid.x, 0, mid.y)), 0):
				var fk := "cell:%d:%d" % [sc.x, sc.y]
				if not (base.get("pieces") as Dictionary).has(fk):
					main.call("do_op", {"op": "place", "key": fk, "kind": "floor", "y": base.call("level_for", fk, main.call("_cell_ground", fk)), "extra": {}})
		var p := Vector3(mid.x, 0, mid.y)
		if place == "edge":
			p.z = cell.y * VoidBuild.CELL + 0.05
		var key := VoidBuild.key_at(kind, p)
		player.global_position = Vector3(mid.x + 3.0, gen.height(mid.x + 3.0, mid.y) + 0.3, mid.y)
		await tree.physics_frame
		var y: float = base.call("level_for", key, main.call("_cell_ground", key))
		var op := {"op": "place", "key": key, "kind": kind, "y": y, "extra": {"dir": 0}}
		var why: String = main.call("validate_op", op, 1)
		if why != "":
			out.append("%s (%s at %s): refused, %s" % [kind, place, key, why])
			continue
		main.call("do_op", op)
		if not (base.get("pieces") as Dictionary).has(key):
			out.append("%s (%s at %s): op passed but no piece" % [kind, place, key])
			continue
		placed += 1
	out.append("placed %d of %d" % [placed, kinds.size()])
	print("yard ", "\n yard ".join(out))
	var f := FileAccess.open("/tmp/outhold-playtest/yard.txt", FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	if DisplayServer.get_name() != "headless":
		main.get("sky").time = SkyCycle.DAY_SECONDS * 0.4
		main.get("hud").visible = false
		var cam := Camera3D.new()
		main.add_child(cam)
		var centre := VoidBuild.cell_centre(origin + Vector2i(16, 10))
		var ground := gen.height(centre.x, centre.y)
		for shot: Array in [["a", Vector3(centre.x, ground + 30, centre.y + 34)], ["b", Vector3(centre.x - 30, ground + 22, centre.y - 26)]]:
			cam.global_position = shot[1]
			cam.look_at(Vector3(centre.x, ground, centre.y))
			cam.make_current()
			for k in 90:
				await tree.process_frame
			await RenderingServer.frame_post_draw
			tree.root.get_viewport().get_texture().get_image().save_png("/tmp/outhold-playtest/yard_%s.png" % shot[0])
	return ""
