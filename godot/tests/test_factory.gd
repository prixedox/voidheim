extends TestCase


## miner → 3 belts → smelter → 2 belts → chest, all along +x.
func _line() -> Factory:
	var f := Factory.new()
	f.add_machine(Vector2i(0, 0), "miner", 1, "", "iron_ore")
	for x in range(1, 4):
		f.add_belt(Vector2i(x, 0), 1)
	f.add_machine(Vector2i(4, 0), "smelter_m", 1, "iron_ingot")
	for x in range(5, 7):
		f.add_belt(Vector2i(x, 0), 1)
	f.add_machine(Vector2i(7, 0), "chest", 1)
	return f


func test_ore_becomes_ingots_in_the_chest() -> void:
	var f := _line()
	f.run(60.0)
	var chest: Dictionary = f.machines[Vector2i(7, 0)].input
	# A miner digs one ore per 2 s; two ore make an ingot: about 15 a minute, less the time to fill the line.
	check(Inventory.count(chest, "iron_ingot") >= 10 and Inventory.count(chest, "iron_ingot") <= 15, "ingots after a minute: %s" % [chest])


func test_belt_carries_about_one_item_a_second() -> void:
	var f := Factory.new()
	f.add_machine(Vector2i(0, 0), "chest", 1)
	f.machines[Vector2i(0, 0)].output = {"stone": 100}
	f.machines[Vector2i(0, 0)].kind = "chest"
	for x in range(1, 6):
		f.add_belt(Vector2i(x, 0), 1)
	f.add_machine(Vector2i(6, 0), "chest", 1)
	f.run(70.0)
	var got := Inventory.count(f.machines[Vector2i(6, 0)].input, "stone")
	check(got >= 55 and got <= 62, "belt moved %d stone in 70 s" % got)


func test_a_blocked_line_stops_without_losing_anything() -> void:
	var f := _line()
	# Take the chest away: ingots back up on the belts and in the smelter.
	f.machines.erase(Vector2i(7, 0))
	f.run(200.0)
	var all := f.census()
	check(Inventory.count(all, "iron_ingot") > 0, "nothing made")
	check(Inventory.count(f.machines[Vector2i(0, 0)].output, "iron_ore") == Factory.OUT_CAP, "miner did not stop at its cap")
	var before := f.census()
	f.run(30.0)
	check(f.census() == before, "a stopped line changed: %s → %s" % [before, f.census()])


func test_no_power_no_work() -> void:
	var f := _line()
	f.run(30.0, 0.0)
	check(f.census().is_empty(), "made things without power: %s" % [f.census()])
	check(f.demand() > 0.0, "machines draw no power")


func test_removing_returns_contents() -> void:
	var f := _line()
	f.run(20.0)
	var held := f.remove(Vector2i(4, 0))
	check(not held.is_empty(), "smelter held nothing after 20 s")
	check(not f.machines.has(Vector2i(4, 0)), "smelter still there")


func test_machine_recipes_exist() -> void:
	for kind: String in Factory.MACHINES:
		for r: String in Factory.MACHINES[kind].recipes:
			check(Recipes.DEFS.has(r), "%s runs unknown recipe %s" % [kind, r])


func test_power_supply_and_share() -> void:
	check_near(Factory.supply({"solar_panel": 2}, 0.5, 0.0), 8.0, 0.001, "two panels at half daylight")
	check_near(Factory.supply({"solar_panel": 2}, 0.0, 0.0), 0.0, 0.001, "panels at night")
	check_near(Factory.power_share(10.0, 20.0), 0.5, 0.001, "half the demand met")
	check_near(Factory.power_share(0.0, 0.0), 1.0, 0.001, "no demand, full share")


func test_factory_pieces_can_be_built() -> void:
	for kind: String in Factory.MACHINES:
		check(VoidBuild.PIECES.has(kind), "machine %s has no build piece" % kind)
	for kind: String in Factory.SOURCES:
		check(VoidBuild.PIECES.has(kind), "source %s has no build piece" % kind)
	check(VoidBuild.key_at("belt", Vector3(3, 0, -1)) == "fac:1:-1", "factory key")


func test_splitter_shares_between_its_ways() -> void:
	var f := Factory.new()
	f.add_machine(Vector2i(0, 0), "chest", 1)
	f.machines[Vector2i(0, 0)].output = {"stone": 30}
	f.add_belt(Vector2i(1, 0), 1)
	f.add_machine(Vector2i(2, 0), "splitter", 1)
	# Front (+x), left (north, -z) and right (south, +z), each into a chest.
	f.add_belt(Vector2i(3, 0), 1)
	f.add_machine(Vector2i(4, 0), "chest", 1)
	f.add_belt(Vector2i(2, -1), 0)
	f.add_machine(Vector2i(2, -2), "chest", 0)
	f.add_belt(Vector2i(2, 1), 2)
	f.add_machine(Vector2i(2, 2), "chest", 2)
	f.run(60.0)
	var counts: Array[int] = []
	for c: Vector2i in [Vector2i(4, 0), Vector2i(2, -2), Vector2i(2, 2)]:
		counts.append(Inventory.count(f.machines[c].input, "stone"))
	check(counts.min() >= 8 and counts.reduce(func(a: int, b: int) -> int: return a + b) == 30, "split %s" % [counts])


func test_merger_joins_two_lines() -> void:
	var f := Factory.new()
	for z: int in [-1, 1]:
		f.add_machine(Vector2i(0, z * 2), "chest", 1)
		f.machines[Vector2i(0, z * 2)].output = {"ice": 5}
	f.machines[Vector2i(0, -2)].dir = 2
	f.machines[Vector2i(0, 2)].dir = 0
	f.add_belt(Vector2i(0, -1), 2)
	f.add_belt(Vector2i(0, 1), 0)
	f.add_machine(Vector2i(0, 0), "merger", 1)
	f.add_belt(Vector2i(1, 0), 1)
	f.add_machine(Vector2i(2, 0), "chest", 1)
	f.run(40.0)
	check(Inventory.count(f.machines[Vector2i(2, 0)].input, "ice") == 10, "merged %s" % [f.machines[Vector2i(2, 0)].input])


func test_batteries_carry_the_night() -> void:
	var day := Factory.batteries(0.0, 3000.0, 30.0, 10.0, 100.0)
	check_near(float(day.charge), 2000.0, 0.001, "charged by the surplus")
	var night := Factory.batteries(2000.0, 3000.0, 0.0, 10.0, 100.0)
	check_near(float(night.charge), 1000.0, 0.001, "drained by demand")
	check_near(float(night.share), 1.0, 0.001, "night demand met from the battery")
	var flat := Factory.batteries(50.0, 3000.0, 0.0, 10.0, 10.0)
	check(float(flat.charge) == 0.0 and float(flat.share) < 1.0, "a flat battery still met demand: %s" % [flat])


func test_production_is_counted() -> void:
	var f := _line()
	f.run(30.0)
	check(Inventory.count(f.produced, "iron_ore") >= 14 and Inventory.count(f.produced, "iron_ingot") >= 5, "produced %s" % [f.produced])


func test_catch_up_after_an_hour_matches_the_rate() -> void:
	var f := _line()
	f.catch_up(3600.0)
	var ingots := Inventory.count(f.machines[Vector2i(7, 0)].input, "iron_ingot")
	# 15 ingots a minute, less the minute or so the line takes to fill.
	check(ingots >= 830 and ingots <= 905, "an hour away made %d ingots" % ingots)
	var g := _line()
	g.catch_up(200.0)
	check(Inventory.count(g.machines[Vector2i(7, 0)].input, "iron_ingot") <= 50, "a short absence was extrapolated")


func test_fast_belt_carries_twice_as_much() -> void:
	var f := Factory.new()
	f.add_machine(Vector2i(0, 0), "chest", 1)
	f.machines[Vector2i(0, 0)].output = {"stone": 300}
	for x in range(1, 6):
		f.add_belt(Vector2i(x, 0), 1, Factory.BELT_SPEEDS.fast_belt)
	f.add_machine(Vector2i(6, 0), "chest", 1)
	f.run(70.0)
	var got := Inventory.count(f.machines[Vector2i(6, 0)].input, "stone")
	check(got >= 115 and got <= 130, "fast belt moved %d stone in 70 s" % got)


func test_a_belt_fed_from_the_side_turns_a_corner() -> void:
	# A belt at (1, 0) running east (+x).
	var pieces := {"fac:1:0": {"kind": "belt", "y": 0.0, "dir": 1}}
	check(Base.belt_turn(pieces, "fac:1:0") == 0, "nothing feeding it: straight")
	# Fed from the north (a belt there facing south): +x in its own frame (built facing +z, turned east).
	pieces["fac:1:-1"] = {"kind": "belt", "y": 0.0, "dir": 2}
	check(Base.belt_turn(pieces, "fac:1:0") == 1, "fed from the north: %d" % Base.belt_turn(pieces, "fac:1:0"))
	# A belt behind it feeding straight in wins.
	pieces["fac:0:0"] = {"kind": "belt", "y": 0.0, "dir": 1}
	check(Base.belt_turn(pieces, "fac:1:0") == 0, "fed from behind too: straight")
	pieces.erase("fac:0:0")
	pieces.erase("fac:1:-1")
	# From the south it's -x; a belt beside it facing away doesn't feed it.
	pieces["fac:1:1"] = {"kind": "belt", "y": 0.0, "dir": 0}
	pieces["fac:1:-1"] = {"kind": "belt", "y": 0.0, "dir": 0}
	check(Base.belt_turn(pieces, "fac:1:0") == -1, "fed from the south: %d" % Base.belt_turn(pieces, "fac:1:0"))


func test_a_pad_set_to_one_item_loads_only_that_and_its_fuel() -> void:
	var f := Factory.new()
	f.add_machine(Vector2i(0, 0), "chest", 1)
	f.machines[Vector2i(0, 0)].output = {"hydrogen_cell": 2, "stone": 3}
	f.add_belt(Vector2i(1, 0), 1)
	f.add_machine(Vector2i(2, 0), "landing_pad", 1)
	f.machines[Vector2i(2, 0)].filter = "iron_ingot"
	f.run(30.0)
	var pad: Dictionary = f.machines[Vector2i(2, 0)].input
	check(Inventory.count(pad, "stone") == 0, "a pad loading only ingots took stone: %s" % [pad])
	check(Inventory.count(pad, "hydrogen_cell") == 2, "the pad refused its fuel: %s" % [pad])
	check(Factory.cargo_items().has("iron_ingot") and Factory.cargo_items().has("iron_ore"), "cargo list: %s" % [Factory.cargo_items()])


func test_a_battery_that_covers_the_need_gives_full_power() -> void:
	# v14 W1: supplied + drawn / dt came back a hair under demand for some frame lengths (0.9999999).
	var short := []
	for i in 400:
		var dt := 0.001 + i * 0.00137
		for supplied: float in [0.0, 1.3, 2.7, 6.1]:
			var b := Factory.batteries(500.0, 1000.0, supplied, 7.3, dt)
			if float(b.share) != 1.0:
				short.append([dt, supplied, b.share])
	check(short.is_empty(), "a full battery gave less than full power: %s" % [short.slice(0, 3)])


func test_a_smelter_with_nothing_after_it_is_emptied_by_hand() -> void:
	# v14 PT8: the goal "factory" asks for miner, belts and a smelter; with nothing carrying its ingots off
	# it stops at OUT_CAP, and the hand takes those (its output), where a chest's is its holding.
	var f := _line()
	for x in range(5, 8):
		f.remove(Vector2i(x, 0))
	f.run(120.0)
	var sm: Dictionary = f.machines[Vector2i(4, 0)]
	check(Inventory.count(sm.output, "iron_ingot") == Factory.OUT_CAP, "the smelter did not stop at its cap: %s" % [sm.output])
	check(Factory.take_slot("smelter_m") == "output" and Factory.take_slot("chest") == "input" and Factory.take_slot("big_chest") == "input", "take slots")
	sm[Factory.take_slot(sm.kind)] = {}
	f.run(10.0)
	check(Inventory.count(sm.output, "iron_ingot") > 0, "the smelter did not start again once emptied")
