## Conveyor lifts and factory storeys in the real game (v11 J9): on a floor with a second storey over
## part of it, a chest of stone feeds a belt into a lift on the ground storey; the lift sends it up onto
## a belt on the upper floor, which carries it into a chest up there. The co-op op refuses a miner up a
## storey and a belt in the lift's top, the upper chest's contents are saved under its storey's key, and
## the lift is drawn with its model and stands solid.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var base: Base = main.get("base")
	var factory: Factory = main.get("factory")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var a := VoidBuild.cell_of(player.global_position) + Vector2i(-2, 2)
	var y := -INF
	for i in 6:
		y = maxf(y, main.call("_cell_ground", "cell:%d:%d" % [a.x + i, a.y]))
	y = ceilf(y * 4.0) / 4.0 + 0.05
	for i in 6:
		main.call("do_op", {"op": "place", "key": "cell:%d:%d" % [a.x + i, a.y], "kind": "floor", "y": y, "extra": {}})
	for i: int in [3, 4, 5]:
		var up := VoidBuild.at_level("cell:%d:%d" % [a.x + i, a.y], 1)
		main.call("do_op", {"op": "place", "key": up, "kind": "floor", "y": base.level_for(up, y), "extra": {}})
	# Ground: chest, belt, lift; upper storey: belt, chest. All facing east (+x).
	var line := [["chest", 0, 0], ["belt", 1, 0], ["lift", 2, 0], ["belt", 3, 1], ["chest", 4, 1]]
	for p: Array in line:
		var key := VoidBuild.at_level("fac:%d:%d" % [a.x + int(p[1]), a.y], int(p[2]))
		main.call("do_op", {"op": "place", "key": key, "kind": p[0], "y": base.level_for(key, y), "extra": {"dir": 1}})
		if not base.pieces.has(key):
			return "%s at %s wasn't built" % [p[0], key]
	var upper_chest := VoidBuild.at_level("fac:%d:%d" % [a.x + 4, a.y], 1)
	if absf(float(base.pieces[upper_chest].y) - (y + VoidBuild.WALL_HEIGHT)) > 0.01:
		return "the upper chest sits at %.2f, not a storey over the floor at %.2f" % [base.pieces[upper_chest].y, y]
	var me: int = main.multiplayer.get_unique_id()
	var spare := VoidBuild.at_level("fac:%d:%d" % [a.x + 5, a.y], 1)
	if main.call("validate_op", {"op": "place", "key": spare, "kind": "smelter_m", "y": y, "extra": {"dir": 1}}, me) != "":
		return "the co-op op refused a smelter on the upper floor: %s" % main.call("validate_op", {"op": "place", "key": spare, "kind": "smelter_m", "y": y, "extra": {"dir": 1}}, me)
	if main.call("validate_op", {"op": "place", "key": spare, "kind": "miner", "y": y, "extra": {"dir": 1}}, me) == "":
		return "the co-op op let a miner go up a storey"
	if main.call("validate_op", {"op": "place", "key": VoidBuild.at_level("fac:%d:%d" % [a.x + 2, a.y], 1), "kind": "belt", "y": y, "extra": {"dir": 1}}, me) == "":
		return "the co-op op let a belt go into the lift's top"
	factory.machine_at(Vector2i(a.x, a.y)).output = {"stone": 6}
	var got := 0
	for f in 160:
		await tree.create_timer(0.25).timeout
		got = Inventory.count(factory.machine_at(Vector2i(a.x + 4, a.y), 1).get("input", {}), "stone")
		if got == 6:
			break
	if got != 6:
		return "the upper chest got %d of 6 stone after the lift: census %s" % [got, factory.census()]
	var saved: Dictionary = main.call("_factory_contents")
	if (saved.get(upper_chest, {}) as Dictionary).get("input", {}).get("stone") != 6:
		return "the upper chest's stone isn't saved under %s: %s" % [upper_chest, saved.keys()]
	# The upper chest lends to building like one on the ground: a cost the pack can't pay is fetched from it.
	player.inventory = {"hand_drill": 1}
	var paid := [false]
	if not main.call("_fetch_for", {"stone": 4}, func() -> void: paid[0] = true):
		return "building found no stone in the upper storey's chest (chests near %s)" % [main.call("_chests_near", player.global_position)]
	if not paid[0] or Inventory.count(player.inventory, "stone") != 4 or Inventory.count(factory.machine_at(Vector2i(a.x + 4, a.y), 1).input, "stone") != 2:
		return "the upper chest didn't pay 4 stone: pack %s, chest %s" % [player.inventory, factory.machine_at(Vector2i(a.x + 4, a.y), 1).input]
	var lift_key := "fac:%d:%d" % [a.x + 2, a.y]
	if not base.has_node_for(lift_key):
		return "the lift has no body"
	var hit: Dictionary = (main as Node3D).get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(VoidBuild.cell_centre(Vector2i(a.x + 2, a.y)).x, y + 2.0, a.y * VoidBuild.CELL - 3.0), Vector3(VoidBuild.cell_centre(Vector2i(a.x + 2, a.y)).x, y + 2.0, a.y * VoidBuild.CELL + 1.0)))
	if hit.is_empty() or base.key_of(hit.collider) != lift_key:
		return "the lift doesn't stand solid at a storey's height: hit %s" % [hit]
	# Taking the lift down hands back what it held and frees the storey over it.
	main.call("do_op", {"op": "remove", "key": lift_key})
	if not factory.storey(1)._lift_tops.is_empty():
		return "a removed lift still reaches the storey above"
	return ""
