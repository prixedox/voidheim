## The Holders' Beacon in the real game: locked until its drawings are found, one only; placed, it shows
## its site; each phase handed in at it (E) raises the next part of the tower and makes the mast solid;
## the last lights it: a beam goes up, the last goal is met and the ending tells of it.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var base: Base = main.get("base")
	var save: SaveData = main.get("save")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	if not (main.call("_locked", "beacon") as String).contains("drawings"):
		return "the Beacon is open before its drawings: %s" % main.call("_locked", "beacon")
	save.goal = Goals.index("beacon")
	if main.call("_locked", "beacon") != "":
		return "with the drawings found the Beacon is still locked: %s" % main.call("_locked", "beacon")
	var c := VoidBuild.cell_of(player.global_position + Vector3(6, 0, 0))
	var key := "fac:%d:%d" % [c.x, c.y]
	base.place(key, "beacon", base.level_for(key, main.call("_cell_ground", key)), {"dir": 0})
	main.call("_factory_add", key, base.pieces[key])
	if main.call("_locked", "beacon") == "":
		return "a second Beacon can be built"
	var body := base.get("_nodes")[key] as Node3D
	var shown := func() -> Array:
		return Beacon.parts(Beacon.PHASES.size()).filter(func(p: String) -> bool: return (body.get_node(p) as Node3D).visible)
	if shown.call() != [Beacon.SITE]:
		return "a fresh Beacon shows %s, not just its site" % [shown.call()]
	var panel: ChoicePanel = main.get("choices")
	for i in Beacon.PHASES.size():
		player.inventory = Inventory.merge(player.inventory, Beacon.PHASES[i].cost)
		main.call("_use_factory", key)
		if not panel.visible:
			return "E on the Beacon opened nothing"
		panel.picked.emit("beacon:hand_in")
		panel.close()
		await tree.process_frame
		if save.beacon != i + 1 or not save.beacon_paid.is_empty():
			return "after handing in phase %d: beacon %d, paid %s" % [i + 1, save.beacon, save.beacon_paid]
		if shown.call() != Array(Beacon.parts(i + 1)):
			return "after phase %d the Beacon shows %s" % [i + 1, shown.call()]
		if i == 1 and body.get_node_or_null("Mast") == null:
			return "the lattice mast stands but isn't solid"
		if i < Beacon.PHASES.size() - 1 and body.get_node_or_null("Beam") != null:
			return "the Beacon shines before it is lit"
	if body.get_node_or_null("Beam") == null:
		return "the lit Beacon has no beam"
	await tree.create_timer(1.5).timeout
	if save.goal != Goals.LIST.size():
		return "lighting the Beacon didn't meet the last goal (on %d of %d)" % [save.goal, Goals.LIST.size()]
	if not (main.call("_ending") as String).contains("THE BEACON IS LIT"):
		return "the ending doesn't tell of the Beacon"
	return ""
