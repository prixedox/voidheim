## The factory in the real game: a miner beside an iron deposit, a belt into a smelter, a belt into a
## chest, powered by solar panels at noon: iron ingots arrive in the chest and using it hands them over;
## using a smelter hands over the ingots it holds (v14 PT8). Without power, nothing moves.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var base: Base = main.get("base")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	# Find an iron deposit near the landing site.
	var deposit := Vector2.ZERO
	for cx in range(-4, 4):
		for cz in range(-4, 4):
			for n: Dictionary in Nodes.in_cell(gen, cx, cz):
				if n.kind == "iron" and deposit == Vector2.ZERO:
					deposit = Vector2(n.x, n.z)
	if deposit == Vector2.ZERO:
		return "no iron deposit near the landing site"
	var c := VoidBuild.cell_of(Vector3(deposit.x + 3.0, 0, deposit.y))
	if main.call("_ore_near", VoidBuild.cell_centre(c)) != "iron_ore":
		return "no iron within miner reach of %s" % c
	var line: Array = [["miner", {"ore": "iron_ore"}], ["belt", {}], ["belt", {}], ["smelter_m", {"recipe": "iron_ingot"}], ["belt", {}], ["chest", {}]]
	for i in line.size():
		var key := "fac:%d:%d" % [c.x + i, c.y]
		var extra: Dictionary = line[i][1].duplicate()
		extra["dir"] = 1
		base.place(key, line[i][0], base.level_for(key, main.call("_cell_ground", key)), extra)
		main.call("_factory_add", key, base.pieces[key])
	var factory: Factory = main.get("factory")
	var sky: SkyCycle = main.get("sky")
	sky.time = SkyCycle.DAY_SECONDS * 0.1
	for f in 120:
		await tree.process_frame
	if not factory.census().is_empty():
		return "the line ran at night with no power: %s" % [factory.census()]
	for i in 4:
		var pk := "fac:%d:%d" % [c.x + i, c.y + 2]
		base.place(pk, "solar_panel", base.level_for(pk, main.call("_cell_ground", pk)), {"dir": 0})
	sky.time = SkyCycle.DAY_SECONDS * 0.5
	await tree.create_timer(25.0).timeout
	var chest: Dictionary = factory.machines[Vector2i(c.x + 5, c.y)]
	if Inventory.count(chest.input, "iron_ingot") < 2:
		return "after 25 s at noon the chest holds %s; factory %s; power %s" % [chest.input, factory.census(), main.get("power_share")]
	# E on the chest and "take everything" hands over what it holds (aiming is covered by the building check).
	var before := Inventory.count(player.inventory, "iron_ingot")
	main.call("_use_factory", "fac:%d:%d" % [c.x + 5, c.y])
	(main.get("choices") as ChoicePanel).picked.emit("chest:take")
	(main.get("choices") as ChoicePanel).close()
	if Inventory.count(player.inventory, "iron_ingot") <= before or not (chest.input as Dictionary).is_empty():
		return "using the chest did not hand over its ingots: pack %s, chest %s" % [player.inventory, chest.input]
	var rates: Dictionary = main.call("per_minute")
	if float(rates.get("iron_ingot", 0.0)) <= 0.0:
		return "production panel shows no ingots per minute: %s" % [rates]
	# v14 PT8: a smelter holding ingots nothing carried off (the goal's line has no chest): E offers them,
	# and taking them puts them in the pack and empties it.
	var sk := "fac:%d:%d" % [c.x + 3, c.y]
	var sm: Dictionary = factory.machines[Vector2i(c.x + 3, c.y)]
	sm.output = {"iron_ingot": 4}
	var had := Inventory.count(player.inventory, "iron_ingot")
	main.call("_use_factory", sk)
	var offered := (main.get("choices") as ChoicePanel).find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.begins_with("Take what it made"))
	(main.get("choices") as ChoicePanel).picked.emit("chest:take")
	(main.get("choices") as ChoicePanel).close()
	if not offered or Inventory.count(player.inventory, "iron_ingot") < had + 4 or not (sm.output as Dictionary).is_empty():
		return "E on a smelter holding ingots: offered %s, pack %d -> %d, smelter still holds %s" % [offered, had, Inventory.count(player.inventory, "iron_ingot"), sm.output]
	# E on the smelter opens its recipe picker; picking switches what it makes.
	main.call("_use_factory", sk)
	var picker: ChoicePanel = main.get("choices")
	if not picker.visible:
		return "using the smelter did not open its recipe picker"
	picker.picked.emit("recipe:copper_ingot")
	picker.close()
	await tree.create_timer(0.2).timeout
	if factory.machines[Vector2i(c.x + 3, c.y)].recipe != "copper_ingot" or base.pieces[sk].recipe != "copper_ingot":
		return "picking copper left the smelter on %s" % factory.machines[Vector2i(c.x + 3, c.y)].recipe
	# A battery charged by day keeps the line running at night.
	var bk := "fac:%d:%d" % [c.x, c.y + 4]
	base.place(bk, "battery", base.level_for(bk, main.call("_cell_ground", bk)), {"dir": 0})
	await tree.create_timer(6.0).timeout
	if float(main.get("battery_charge")) <= 0.0:
		return "battery did not charge at noon"
	sky.time = SkyCycle.DAY_SECONDS * 0.05
	await tree.create_timer(1.0).timeout
	if float(main.get("power_share")) < 1.0:
		return "at night with a charged battery the share is %s" % main.get("power_share")
	return ""
