## The milestone terminal in the real game: machines of a later tier can't be built; handing the terminal
## the first tier's parts, part from the pack and part from a chest in reach, finishes it and opens them.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var base: Base = main.get("base")
	var factory: Factory = main.get("factory")
	var save: SaveData = main.get("save")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	if save.milestone != 0:
		return "a new world starts at milestone %d" % save.milestone
	if main.call("_locked", "belt") != "" or main.call("_locked", "terminal") != "":
		return "the first factory is locked: %s" % main.call("_locked", "belt")
	if main.call("_locked", "splitter") == "":
		return "a tier-1 machine is open before its milestone"
	var c := VoidBuild.cell_of(player.global_position + Vector3(4, 0, 0))
	var tk := "fac:%d:%d" % [c.x, c.y]
	var ck := "fac:%d:%d" % [c.x, c.y + 1]
	for p: Array in [[tk, "terminal"], [ck, "chest"]]:
		base.place(p[0], p[1], base.level_for(p[0], main.call("_cell_ground", p[0])), {"dir": 0})
		main.call("_factory_add", p[0], base.pieces[p[0]])
	factory.machines[Vector2i(c.x, c.y + 1)].input = {"plate": 10}
	player.inventory = Inventory.merge(player.inventory, {"plate": 15, "wire": 30})
	main.call("_use_factory", tk)
	var panel: ChoicePanel = main.get("choices")
	if not panel.visible:
		return "using the terminal opened nothing"
	panel.picked.emit("terminal:hand_in")
	panel.close()
	await tree.process_frame
	if save.milestone != 1 or not save.milestone_paid.is_empty():
		return "after handing in, milestone %d, paid %s, pack %s" % [save.milestone, save.milestone_paid, player.inventory]
	if Inventory.count(player.inventory, "wire") != 10:
		return "the terminal took the wrong amount of wire: pack %s" % [player.inventory]
	var left := Inventory.count(player.inventory, "plate") + Inventory.count(factory.machines[Vector2i(c.x, c.y + 1)].input, "plate")
	if left != 5:
		return "the terminal took the wrong amount of plate: %d left" % left
	if main.call("_locked", "splitter") != "":
		return "the splitter is still locked after its milestone: %s" % main.call("_locked", "splitter")
	if main.call("_locked", "assembler") == "":
		return "the next tier opened too"
	return ""
