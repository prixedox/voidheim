## The sink in the real game: items in a powered sink turn into credits in the save; the terminal sells a
## hydrogen cell for credits, and refuses when they run short. A storage container holds its contents.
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
	var save: SaveData = main.get("save")
	(main.get("sky") as SkyCycle).time = SkyCycle.DAY_SECONDS * 0.5
	var c := VoidBuild.cell_of(player.global_position + Vector3(4, 0, 0))
	var sk := "fac:%d:%d" % [c.x, c.y]
	var tk := "fac:%d:%d" % [c.x, c.y + 2]
	for p: Array in [[sk, "sink"], [tk, "terminal"]]:
		base.place(p[0], p[1], base.level_for(p[0], main.call("_cell_ground", p[0])), {"dir": 0})
		main.call("_factory_add", p[0], base.pieces[p[0]])
	for i in 6:
		var pk := "fac:%d:%d" % [c.x + 2 + i, c.y + 4]
		base.place(pk, "solar_panel", base.level_for(pk, main.call("_cell_ground", pk)), {"dir": 0})
	var before := save.credits
	factory.machines[Vector2i(c.x, c.y)].input = {"computer": 2}
	await tree.create_timer(1.0).timeout
	if save.credits - before != Sink.value("computer") * 2:
		return "sinking two computers paid %d credits" % (save.credits - before)
	save.credits = Sink.SHOP.hydrogen_cell
	player.inventory = {}
	main.set("_choice_key", tk)
	main.call("_on_choice_picked", "buy:hydrogen_cell")
	await tree.process_frame
	if Inventory.count(player.inventory, "hydrogen_cell") != 1 or save.credits != 0:
		return "buying a cell: pack %s, credits %d" % [player.inventory, save.credits]
	main.call("_on_choice_picked", "buy:hydrogen_cell")
	await tree.process_frame
	if Inventory.count(player.inventory, "hydrogen_cell") != 1:
		return "bought with no credits"
	main.call("_gather_save")
	return ""
