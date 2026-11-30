## J3's leftovers in the real game (v11 J7): with milestones 7 and 8 done the refinery and packager can be
## built; a refinery melts resin to plastic and a packager packs biofuel in it, powered at noon, the
## refinery's heater window lit and the packager's filler head modelled.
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
	if Milestones.open("refinery", 6) or Milestones.open("packager", 7):
		return "the refinery or packager is open before its milestone"
	save.milestone = Milestones.TIERS.size()
	if not (Milestones.open("refinery", save.milestone) and Milestones.open("packager", save.milestone)):
		return "milestones 7 and 8 don't open the refinery and packager"
	var c := VoidBuild.cell_of(player.global_position + Vector3(6, 0, 0))
	var line := [["refinery", "plastic", {"resin": 6}], ["packager", "packaged_fuel", {"biofuel": 2, "plastic": 1}]]
	for i in line.size():
		var key := "fac:%d:%d" % [c.x + i * 2, c.y]
		base.place(key, line[i][0], base.level_for(key, main.call("_cell_ground", key)), {"dir": 0, "recipe": line[i][1]})
		main.call("_factory_add", key, base.pieces[key])
		factory.machines[Vector2i(c.x + i * 2, c.y)].input = line[i][2]
	for i in 6:
		var pk := "fac:%d:%d" % [c.x + i, c.y + 3]
		base.place(pk, "solar_panel", base.level_for(pk, main.call("_cell_ground", pk)), {"dir": 0})
	(main.get("sky") as SkyCycle).time = SkyCycle.DAY_SECONDS * 0.5
	await tree.create_timer(8.0).timeout
	var plastic := Inventory.count(factory.machines[Vector2i(c.x, c.y)].output, "plastic")
	if plastic < 4:
		return "the refinery made %d plastic from 6 resin" % plastic
	if Inventory.count(factory.machines[Vector2i(c.x + 2, c.y)].output, "packaged_fuel") != 1:
		return "the packager holds %s" % [factory.machines[Vector2i(c.x + 2, c.y)]]
	var nodes: Dictionary = base.get("_nodes")
	if (nodes["fac:%d:%d" % [c.x, c.y]] as Node).get_node_or_null("Glow") == null:
		return "the refinery has no heater window"
	if (nodes["fac:%d:%d" % [c.x + 2, c.y]] as Node).get_node_or_null("Press") == null:
		return "the packager has no filler head"
	return ""
