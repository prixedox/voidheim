## The late-game chain in the real game (v11 J8): the blender, converter, particle accelerator and quantum
## encoder stay locked until milestones 9 and 10; built and run at night off a fission plant burning a
## plutonium rod, each makes its part, and each shows its moving part.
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
	save.milestone = 8
	for kind: String in ["blender", "converter", "accelerator", "encoder"]:
		if main.call("_locked", kind) == "":
			return "the %s is open at milestone 8" % kind
	save.milestone = 9
	if main.call("_locked", "converter") != "" or main.call("_locked", "accelerator") == "":
		return "milestone 9 opens the wrong machines"
	save.milestone = 10
	if main.call("_locked", "encoder") != "":
		return "milestone 10 leaves the encoder locked: %s" % main.call("_locked", "encoder")
	(main.get("sky") as SkyCycle).time = 0.0
	var c := VoidBuild.cell_of(player.global_position + Vector3(6, 0, 0))
	var line := [["converter", "rare_earth", {"silica": 6, "stone": 4, "acid": 1}, "rare_earth", 1],
		["blender", "coolant", {"acid": 1, "ice": 2, "aluminium_ingot": 1}, "coolant", 2],
		["accelerator", "exotic_matter", {"helium3": 4, "superconductor": 1, "iridium_ingot": 1}, "exotic_matter", 1],
		["encoder", "holder_cipher", {"holder_relic": 1, "computer": 1}, "holder_cipher", 4]]
	for i in line.size():
		var key := "fac:%d:%d" % [c.x + i * 2, c.y]
		base.place(key, line[i][0], base.level_for(key, main.call("_cell_ground", key)), {"dir": 0, "recipe": line[i][1]})
		main.call("_factory_add", key, base.pieces[key])
		factory.machines[Vector2i(c.x + i * 2, c.y)].input = line[i][2]
	var pk := "fac:%d:%d" % [c.x + 2, c.y + 4]
	base.place(pk, "fission_plant", base.level_for(pk, main.call("_cell_ground", pk)), {"dir": 0})
	main.call("_factory_add", pk, base.pieces[pk])
	var plant: Dictionary = factory.machines[Vector2i(c.x + 2, c.y + 4)]
	plant.input = {"plutonium_rod": 1}
	await tree.create_timer(Factory.MACHINES.accelerator.seconds + 3.0).timeout
	if Inventory.count(plant.output, "spent_rod") != 1 or float(main.get("_supplied")) < 399.0:
		return "the fission plant didn't burn its plutonium rod: %s, %s kW" % [plant, main.get("_supplied")]
	var nodes: Dictionary = base.get("_nodes")
	for i in line.size():
		var m: Dictionary = factory.machines[Vector2i(c.x + i * 2, c.y)]
		if Inventory.count(m.output, line[i][3]) != line[i][4]:
			return "the %s holds %s" % [line[i][0], m]
		var spin := (nodes["fac:%d:%d" % [c.x + i * 2, c.y]] as Node).get_node_or_null("Spin") as Node3D
		if spin == null:
			return "the %s has no moving part" % line[i][0]
	return ""
