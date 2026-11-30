extends TestCase
## The whole economy hangs together: everything any recipe, piece, ship block or milestone asks for can be
## got from what the worlds give (deposits, creatures, fish, points' loot, salvage) through recipes, and every
## item made is wanted by something or useful in itself.


## What can be had without trade: raw drops, then every recipe whose inputs are all had, until nothing new.
static func obtainable() -> Dictionary:
	# Scrap comes from ship blocks broken by anything but a grinder (Ship.scrap).
	var have := {"hand_drill": true, "fish": true, "scrap_metal": true}
	for k: String in Nodes.KINDS:
		for id: String in Nodes.KINDS[k].drops:
			have[id] = true
	for k: String in Creatures.DEFS:
		for id: String in Creatures.DEFS[k].drops:
			have[id] = true
	# Salvage: vault lockers and wrecks (v11 J8: the Holders' relics come only from them).
	for id: String in Vaults.LOOT.keys() + Wrecks.salvage("any:wreck:0").keys():
		if id != "credits":
			have[id] = true
	for k: String in Points.LOOT:
		for id: String in Points.LOOT[k]:
			if id != "credits":
				have[id] = true
	var grew := true
	while grew:
		grew = false
		for c: String in Farm.CROPS:
			if have.has(Farm.CROPS[c].seed) and not have.has(c):
				have[c] = true
				grew = true
		# What a generator leaves behind once it burns something had (the fission plant's spent rods).
		for g: Dictionary in Factory.GENERATORS.values():
			if g.has("waste") and not have.has(g.waste) and (g.fuels as Dictionary).keys().any(func(id: String) -> bool: return have.has(id)):
				have[g.waste] = true
				grew = true
		for r: String in Recipes.DEFS:
			var def: Dictionary = Recipes.DEFS[r]
			if (def.in as Dictionary).keys().all(func(id: String) -> bool: return have.has(id)):
				for id: String in def.out:
					if not have.has(id):
						have[id] = true
						grew = true
	return have


## Every cost in the game: [what asks, {item: n}].
static func costs() -> Array:
	var out := []
	for r: String in Recipes.DEFS:
		out.append(["recipe " + r, Recipes.DEFS[r].in])
	for k: String in VoidBuild.PIECES:
		out.append(["piece " + k, VoidBuild.PIECES[k].cost])
	for k: String in Ship.BLOCKS:
		out.append(["block " + k, Ship.BLOCKS[k].cost])
	for t: Dictionary in Milestones.TIERS:
		out.append(["milestone " + str(t.name), t.cost])
	for t: Dictionary in Beacon.PHASES:
		out.append(["beacon phase " + str(t.name), t.cost])
	return out


func test_every_cost_can_be_paid() -> void:
	var have := obtainable()
	for c: Array in costs():
		for id: String in c[1]:
			check(have.has(id), "%s needs %s, which nothing gives" % [c[0], id])


## A made item nobody wants is a dead end: each must feed a cost, or be gear, food, a kit, fuel or air.
func test_nothing_made_is_a_dead_end() -> void:
	var wanted := {}
	for c: Array in costs():
		for id: String in c[1]:
			wanted[id] = true
	for r: String in Recipes.DEFS:
		for id: String in Recipes.DEFS[r].out:
			var useful := wanted.has(id) or Gear.DEFS.has(id) or Food.DEFS.has(id) or Stims.DEFS.has(id) or Ranged.BOLTS.has(id) or Modules.DEFS.has(id) or Factory.GENERATORS.values().any(func(g: Dictionary) -> bool: return g.fuels.has(id)) or id.ends_with("_kit") \
				or id in ["oxygen_canister", "suit_patch", "hydrogen_cell", "welder"]
			check(useful, "%s is made but nothing wants it" % id)
	for c: String in Farm.CROPS:
		check(wanted.has(c) or Food.DEFS.has(c), "crop %s is grown but nothing wants it" % c)


## Every machine recipe is a real recipe, and a recipe with three inputs runs once they're all in.
func test_machines_make_the_parts() -> void:
	for kind: String in Factory.MACHINES:
		for r: String in Factory.MACHINES[kind].recipes:
			check(Recipes.DEFS.has(r), "%s lists unknown recipe %s" % [kind, r])
	var f := Factory.new()
	f.add_machine(Vector2i(0, 0), "manufacturer", 0, "motor")
	f.machines[Vector2i(0, 0)].input = {"rotor": 1, "steel": 2, "wire": 5}
	f.run(Factory.MACHINES.manufacturer.seconds + 0.5)
	check(Inventory.count(f.machines[Vector2i(0, 0)].output, "motor") == 0, "a motor made one wire short")
	f.machines[Vector2i(0, 0)].input.wire = 6
	f.run(Factory.MACHINES.manufacturer.seconds + 0.5)
	check(Inventory.count(f.machines[Vector2i(0, 0)].output, "motor") == 1, "no motor from a full set: %s" % [f.machines[Vector2i(0, 0)]])


## Better miners dig faster and reach harder deposits; the first miner can't dig a tier-2 vein.
func test_miner_tiers() -> void:
	check(Factory.digs("miner", "iron") and not Factory.digs("miner", "cobalt"), "a Mk I miner digs cobalt")
	check(Factory.digs("miner_2", "cobalt") and Factory.digs("miner_3", "uranium"), "better miners can't reach their tiers")
	var count := func(kind: String) -> int:
		var f := Factory.new()
		f.add_machine(Vector2i.ZERO, kind, 0, "", "iron_ore")
		f.run(8.0)
		return Inventory.count(f.machines[Vector2i.ZERO].output, "iron_ore")
	var one: int = count.call("miner")
	check(count.call("miner_2") >= one * 2 - 1 and count.call("miner_3") >= count.call("miner_2"), "miner rates: %d / %d / %d" % [one, count.call("miner_2"), count.call("miner_3")])
