## The late parts in the progression in the real game: at milestone 10 the plasma thruster and fusion
## reactor are locked (the build menu says so and a placing op is refused); handing the terminal tier
## 11's late parts (capacitors, AI cores, plasma nozzles, ballistic plates) finishes it and opens them.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var base: Base = main.get("base")
	var save: SaveData = main.get("save")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	save.milestone = 10
	var at := player.global_position + Vector3(-6, 0, 0)
	at.y = gen.height(at.x, at.z) + 4.0
	var me := player.multiplayer.get_unique_id()
	for kind: String in ["plasma_thruster", "fusion_reactor"]:
		var op := {"op": "ship_place", "sid": 0, "cell": [0, 0, 0], "kind": kind, "dir": 4, "at": at, "yaw": 0.0}
		if main.call("validate_op", op, me) == "" or main.call("_ship_locked", kind) == "":
			return "a %s can be placed before its milestone" % kind
	var why: String = main.call("validate_op", {"op": "ship_place", "sid": 0, "cell": [0, 0, 0], "kind": "ion_thruster", "dir": 4, "at": at, "yaw": 0.0}, me)
	if main.call("_ship_locked", "ion_thruster") != "" or why != "":
		return "an early block is locked: %s" % why
	var c := VoidBuild.cell_of(player.global_position + Vector3(4, 0, 0))
	var tk := "fac:%d:%d" % [c.x, c.y]
	base.place(tk, "terminal", base.level_for(tk, main.call("_cell_ground", tk)), {"dir": 0})
	main.call("_factory_add", tk, base.pieces[tk])
	player.inventory = Inventory.merge(player.inventory, Milestones.TIERS[10].cost)
	main.call("_use_factory", tk)
	var panel: ChoicePanel = main.get("choices")
	if not panel.visible:
		return "using the terminal opened nothing"
	panel.picked.emit("terminal:hand_in")
	panel.close()
	await tree.process_frame
	if save.milestone != 11:
		return "after handing in tier 11's parts, milestone %d, paid %s" % [save.milestone, save.milestone_paid]
	for id: String in Milestones.TIERS[10].cost:
		if Inventory.count(player.inventory, id) != 0:
			return "the terminal left %s in the pack" % id
	if main.call("_ship_locked", "plasma_thruster") != "":
		return "the plasma thruster is still locked: %s" % main.call("_ship_locked", "plasma_thruster")
	var ships: Array = main.get("ships")
	var before := ships.size()
	main.call("do_op", {"op": "ship_place", "sid": 0, "cell": [0, 0, 0], "kind": "fusion_reactor", "dir": 4, "at": at, "yaw": 0.0})
	if ships.size() != before + 1 or not (ships.back() as ShipBody).ship.blocks.values().any(func(b: Dictionary) -> bool: return b.kind == "fusion_reactor"):
		return "no fusion reactor placed once its milestone is done"
	return ""
