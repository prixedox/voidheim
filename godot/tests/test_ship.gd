extends TestCase


## A small lander: cockpit on a 3 × 3 armour deck, four downward ion thrusters, a gyro, a battery.
func _lander() -> Ship:
	var s := Ship.new()
	for x in range(-1, 2):
		for z in range(-1, 2):
			s.add(Vector3i(x, 0, z), "armor")
	s.add(Vector3i(0, 1, 0), "cockpit")
	for c: Vector3i in [Vector3i(-1, -1, -1), Vector3i(1, -1, -1), Vector3i(-1, -1, 1), Vector3i(1, -1, 1)]:
		s.add(c, "ion_thruster", 3)
	s.add(Vector3i(1, 1, 0), "gyro")
	s.add(Vector3i(-1, 1, 0), "battery")
	return s


func test_mass_and_centre() -> void:
	var s := _lander()
	check_near(s.mass(), 9 * 600.0 + 1200.0 + 4 * 900.0 + 1000.0 + 800.0, 0.001, "mass")
	var com := s.centre_of_mass()
	check(absf(com.z) < 0.001 and absf(com.x) < 0.2, "centre of mass off-centre: %s" % com)


func test_downward_nozzles_push_up() -> void:
	var t := _lander().thrust(0.0)
	check_near(t[2], 4 * 90000.0, 0.001, "upward thrust in vacuum")
	check(t[3] == 0.0 and t[0] == 0.0, "thrust where no nozzle points: %s" % [t])


func test_lift_depends_on_air_and_thruster_kind() -> void:
	var s := _lander()
	check(s.can_lift(Ship.MOON_GRAVITY, 0.0), "ion lander can't lift off a dead moon")
	check(not s.can_lift(Ship.MOON_GRAVITY * 3.0, 1.0), "ion lander lifts in thick air under heavy gravity")
	var a := Ship.new()
	a.add(Vector3i.ZERO, "cockpit")
	a.add(Vector3i(0, -1, 0), "atmo_thruster", 3)
	check(not a.can_lift(Ship.MOON_GRAVITY, 0.0), "atmospheric thruster works in vacuum")
	check(a.can_lift(Ship.MOON_GRAVITY, 1.0), "atmospheric thruster can't lift in air")


func test_breaking_a_bridge_splits_the_ship() -> void:
	var s := Ship.new()
	for x in 5:
		s.add(Vector3i(x, 0, 0), "armor")
	check(s.pieces().size() == 1, "a line of blocks isn't one piece")
	s.blocks.erase(Vector3i(2, 0, 0))
	check(s.pieces().size() == 2, "breaking the middle didn't split it")


func test_blocks_cost_known_items() -> void:
	for kind: String in Ship.BLOCKS:
		for item: String in Ship.BLOCKS[kind].cost:
			check(Items.exists(item), "%s costs unknown %s" % [kind, item])
	check(_lander().has_cockpit() and _lander().power_balance(false) < 0.0, "lander power at rest")


func test_hydrogen_needs_fuel() -> void:
	var s := Ship.new()
	s.add(Vector3i.ZERO, "cockpit")
	s.add(Vector3i(0, -1, 0), "hydrogen_thruster", 3)
	s.add(Vector3i(1, 0, 0), "hydrogen_tank")
	check(s.thrust(0.0, true)[2] > 0.0 and s.thrust(0.0, false)[2] == 0.0, "hydrogen thrust ignores fuel")
	check(s.h2_capacity() > 0.0 and s.h2_burn() > 0.0, "tank or burn missing")


func test_destroying_the_bridge_leaves_two_wrecks() -> void:
	var s := Ship.new()
	s.add(Vector3i(0, 0, 0), "cockpit")
	s.add(Vector3i(1, 0, 0), "armor")
	s.add(Vector3i(2, 0, 0), "ion_thruster", 0)
	s.blocks.erase(Vector3i(1, 0, 0))
	var parts := s.pieces()
	check(parts.size() == 2, "pieces after losing the bridge: %d" % parts.size())


func test_wheels_are_found_and_cost_items() -> void:
	var s := Ship.new()
	s.add(Vector3i.ZERO, "cockpit")
	for c: Vector3i in [Vector3i(-1, -1, -1), Vector3i(1, -1, -1), Vector3i(-1, -1, 1), Vector3i(1, -1, 1)]:
		s.add(c, "wheel")
	check(s.wheels().size() == 4, "wheels: %s" % [s.wheels()])
	check(s.thrust(0.0)[2] == 0.0, "wheels give thrust")


func test_stepping_out_clears_the_widest_block() -> void:
	var s := Ship.new()
	s.add(Vector3i(0, 0, 0), "cockpit")
	check(s.exit_x() > 0.5 * Ship.BLOCK + 0.35, "a pilot steps out inside a one-block ship")
	for c: Vector3i in [Vector3i(-2, 0, -1), Vector3i(2, 0, -1), Vector3i(-2, 0, 1), Vector3i(2, 0, 1)]:
		s.add(c, "wheel")
	check(s.exit_x() > 2.5 * Ship.BLOCK + 0.35, "a pilot steps out inside a five-wide rover's wheel (x %.1f)" % s.exit_x())
	check(s.exit_x() < 2.5 * Ship.BLOCK + 2.0, "a pilot steps out %.1f m off a five-wide rover" % s.exit_x())


## The new blocks: heavy armour is tougher than light, solar panels make power by day, has() finds a block.
func test_more_blocks() -> void:
	check(Ship.block_hp("heavy_armor") > Ship.block_hp("armor") and Ship.block_hp("window") < Ship.block_hp("armor"), "block toughness out of order")
	var s := Ship.new()
	s.add(Vector3i.ZERO, "cockpit")
	s.add(Vector3i(1, 0, 0), "ship_solar")
	check(is_equal_approx(s.solar(1.0), Ship.BLOCKS.ship_solar.solar) and s.solar(0.0) == 0.0, "solar wrong")
	check(s.has("ship_solar") and not s.has("medical_bay"), "has() wrong")
	for kind: String in Ship.BLOCKS:
		check(Ship.MENU.count(kind) == 1, "the ship menu lists %s %d times" % [kind, Ship.MENU.count(kind)])
		for item: String in Ship.BLOCKS[kind].cost:
			check(Items.exists(item), "%s costs unknown %s" % [kind, item])


func test_hold_stows_up_to_its_containers_and_refines_ore() -> void:
	var s := Ship.new()
	s.add(Vector3i.ZERO, "cockpit")
	check(s.hold_capacity() == 0, "a ship with no cargo container has room")
	s.add(Vector3i(1, 0, 0), "cargo")
	s.add(Vector3i(2, 0, 0), "cargo")
	var cap := s.hold_capacity()
	check(cap == 2 * int(Ship.BLOCKS.cargo.cargo), "two containers hold %d" % cap)
	var put := Ship.stow({"stone": cap - 5}, {"iron_ore": 8}, cap)
	check(put.stowed == {"iron_ore": 5} and put.left == {"iron_ore": 3} and Ship.held(put.hold) == cap, "stow past capacity wrong: %s" % [put])
	check(Ship.stow({}, {"ice": 3}, 0).left == {"ice": 3}, "a ship with no room took cargo")
	# Ore turns to bars by the smelter's recipes; what isn't ore stays as it is.
	var hold := Ship.refine({"iron_ore": 5, "stone": 4}, 3)
	check(hold == {"iron_ingot": 2, "iron_ore": 1, "stone": 4}, "refined to %s" % [hold])
	check(Ship.refinable({"stone": 40}) == "", "stone counted as refinable")
	# Iridium needs a nickel bar, which the refinery can make first from nickel ore.
	var belt := Ship.refine({"iridium_ore": 3, "nickel_ore": 2}, 2)
	check(belt == {"iridium_ingot": 1}, "the belt's ores refined to %s" % [belt])
	for recipe: String in Ship.REFINES:
		check(Recipes.DEFS.has(recipe) and Recipes.DEFS[recipe].station == "smelter", "refinery recipe %s isn't a smelter recipe" % recipe)
	s.add(Vector3i(0, -1, 0), "ship_drill", 3)
	check(s.cells_of("ship_drill") == [Vector3i(0, -1, 0)] and s.count("cargo") == 2, "cells_of / count wrong")


func test_air_scrap_and_welding() -> void:
	var s := Ship.new()
	s.add(Vector3i.ZERO, "cockpit")
	check(s.air_capacity() == 0.0, "a ship with no oxygen tank holds air")
	s.add(Vector3i(1, 0, 0), "oxygen_tank")
	s.add(Vector3i(2, 0, 0), "oxygen_tank")
	check(s.air_capacity() == 2.0 * float(Ship.BLOCKS.oxygen_tank.store_o2), "two oxygen tanks hold %s" % s.air_capacity())
	var rover := Ship.new()
	rover.add(Vector3i.ZERO, "cockpit")
	rover.add(Vector3i(1, -1, 0), "wheel")
	check(rover.air_capacity() == Expedition.ROVER_TANK, "a rover lost its own tank")
	check(Ship.scrap("light") == 1 and Ship.scrap("heavy_armor") == 4, "scrap per block wrong")
	check(Ship.weld_cost(1.0) == 1 and Ship.weld_cost(Ship.WELD_PER_PLATE) == 1 and Ship.weld_cost(Ship.WELD_PER_PLATE + 1.0) == 2, "weld cost wrong")
	check(Recipes.DEFS.scrap_iron.in.has("scrap_metal") and Recipes.DEFS.scrap_iron.out.has("iron_ingot"), "scrap doesn't smelt back to iron")


func test_wear_packs_for_guests_and_drops_bad_rows() -> void:
	var s := Ship.new()
	s.add(Vector3i.ZERO, "cockpit")
	s.add(Vector3i(0, -1, 0), "armor")
	var wear := {Vector3i(0, -1, 0): 40.5}
	check(s.unpack_wear(Ship.pack_wear(wear)) == {Vector3i(0, -1, 0): 41.0}, "wear didn't round-trip: %s" % s.unpack_wear(Ship.pack_wear(wear)))
	check(s.unpack_wear(Ship.pack_wear({})) == {}, "no wear unpacked as some")
	check(s.unpack_wear(PackedInt32Array([5, 5, 5, 10])) == {}, "wear on a block the ship lacks was kept")
	check(s.unpack_wear(PackedInt32Array([0, -1, 0, int(s.hp("armor"))])) == {}, "wear past a block's hit points was kept")
	check(s.unpack_wear(PackedInt32Array([0, -1, 0, -3])) == {}, "negative wear was kept")
	check(s.unpack_wear(PackedInt32Array([0, -1, 0])) == {} and s.unpack_wear([0, -1, 0, 10]) == {}, "a malformed row was read")


func test_large_grid_scales_blocks_and_anchors_stations() -> void:
	var small := Ship.new()
	var big := Ship.new()
	big.large = true
	for s: Ship in [small, big]:
		s.add(Vector3i.ZERO, "cockpit")
		s.add(Vector3i(0, -1, 0), "atmo_thruster", 3)
		s.add(Vector3i(1, 0, 0), "cargo")
		s.add(Vector3i(-1, 0, 0), "gyro")
	check(big.cell_size() == 2.0 * small.cell_size(), "a large block isn't twice as wide")
	check(is_equal_approx(big.mass(), 8.0 * small.mass()) and is_equal_approx(big.thrust(1.0)[2], 8.0 * small.thrust(1.0)[2]), "large mass or thrust doesn't scale by eight")
	check(big.hold_capacity() == 8 * small.hold_capacity() and is_equal_approx(big.torque(), 32.0 * small.torque()), "large hold or torque wrong")
	check(big.block_cost("armor").plate == 4 * int(Ship.BLOCKS.armor.cost.plate) and big.hp("armor") == 4.0 * Ship.block_hp("armor"), "large cost or toughness wrong")
	check(big.centre_of_mass().is_equal_approx(2.0 * small.centre_of_mass()), "large centre of mass not on the large grid")
	check(not big.is_station() and not small.is_station(), "a ship with thrusters counted as a station")
	big.blocks.erase(Vector3i(0, -1, 0))
	small.blocks.erase(Vector3i(0, -1, 0))
	check(big.is_station() and not small.is_station(), "only a large grid without thrusters is a station")
	check(not big.fits("wheel") and small.fits("wheel") and big.fits("armor"), "wheels allowed on the large grid")


func test_large_only_blocks_and_station_docking() -> void:
	var small := Ship.new()
	var station := Ship.new()
	station.large = true
	for kind: String in ["docking_port", "large_refinery", "large_cargo"]:
		check(not small.fits(kind) and station.fits(kind), "%s isn't large-grid only" % kind)
	station.add(Vector3i.ZERO, "docking_port")
	station.add(Vector3i(1, 0, 0), "large_cargo")
	station.add(Vector3i(2, 0, 0), "large_refinery")
	station.add(Vector3i(3, 0, 0), "ship_refinery")
	check(station.power_balance(false) < Ship.BLOCKS.large_refinery.power * 8.0, "the large refinery draws no power")
	check(station.refine_batches() == 5, "a large refinery and a small one run %d batches" % station.refine_batches())
	check(station.hold_capacity() == 8 * int(Ship.BLOCKS.large_cargo.cargo), "large cargo holds %d" % station.hold_capacity())
	small.add(Vector3i.ZERO, "cockpit")
	small.add(Vector3i(1, 0, 0), "connector")
	check(small.docks_at(station) and not station.docks_at(small), "a small ship doesn't dock at a station's port")
	var ship := Ship.new()
	ship.large = true
	ship.add(Vector3i.ZERO, "docking_port")
	ship.add(Vector3i(0, -1, 0), "ion_thruster", 3)
	check(not small.docks_at(ship), "a large ship with thrusters counted as a station")
	# The hold goes into the station's cargo as far as there's room; bolts stay for the turrets; tanks fill.
	var got := Ship.dock_supply({"hold": {"iron_ore": 30, "iron_bolt": 5}, "h2": 100.0, "air": 50.0, "h2_cap": 400.0, "air_cap": 300.0},
		{"hold": {"stone": 90}, "h2": 1000.0, "air": 100.0, "cargo": 100})
	check(got.moved == {"iron_ore": 10} and got.ship.hold == {"iron_ore": 20, "iron_bolt": 5} and got.station.hold == {"stone": 90, "iron_ore": 10}, "unloaded %s" % [got])
	check(is_equal_approx(got.ship.h2, 400.0) and is_equal_approx(got.station.h2, 700.0), "hydrogen moved wrong: %s" % [got])
	check(is_equal_approx(got.ship.air, 150.0) and is_equal_approx(got.station.air, 0.0), "air moved wrong: %s" % [got])


func test_turret_kills_go_to_pilot_then_builder() -> void:
	check(ShipBody.turret_credit(7, 5, [1, 5, 7]) == 7, "a flown ship's turret didn't credit its pilot")
	check(ShipBody.turret_credit(0, 5, [1, 5]) == 5, "an unflown ship's turret didn't credit its builder")
	check(ShipBody.turret_credit(0, 5, [1]) == 0, "a builder who left was credited")
	check(ShipBody.turret_credit(0, 0, [1]) == 0, "a ship with no builder credited someone")


## Ship power: reactors and solar panels make it, batteries store it, drills and refineries draw it only
## while working (thrusters never), and short of power the share of the draw met falls. Saves keep the
## charge; older saves load with full batteries.
func test_power_budget_charges_drains_and_runs_short() -> void:
	var s := Ship.new()
	s.add(Vector3i.ZERO, "cockpit")
	s.add(Vector3i(0, -1, 0), "ship_drill", 3)
	s.add(Vector3i(1, 0, 0), "ship_refinery")
	s.add(Vector3i(-1, 0, 0), "ion_thruster", 3)
	check_near(s.power_drawn(false, false), 1.0, 0.001, "idle draw (cockpit only)")
	check_near(s.power_drawn(true, true), 51.0, 0.001, "working draw (cockpit, drill, refinery)")
	check(s.power_made(1.0) == 0.0 and s.battery_capacity() == 0.0, "made or stored power from nothing")
	# Nothing makes or stores power: the machines get nothing.
	var flat := s.power_step(0.0, 1.0, true, true, 0.5)
	check(flat.share == 0.0 and flat.charge == 0.0, "an unpowered ship ran its machines: %s" % [flat])
	# A solar panel by day meets part of the draw.
	s.add(Vector3i(0, 1, 0), "ship_solar")
	check_near(s.power_step(0.0, 1.0, true, true, 0.5).share, 8.0 / 51.0, 0.001, "solar share of the draw")
	check(s.power_step(0.0, 0.0, true, true, 0.5).share == 0.0, "solar worked at night")
	# A battery: idle by day it charges from the panel; working it drains and the machines run full.
	s.add(Vector3i(0, 2, 0), "battery")
	var cap := s.battery_capacity()
	check_near(cap, float(Ship.BLOCKS.battery.store), 0.001, "battery capacity")
	check_near(s.power_step(0.0, 1.0, false, false, 10.0).charge, 70.0, 0.001, "charge from 7 kW spare over 10 s")
	check_near(s.power_step(cap, 1.0, false, false, 10.0).charge, cap, 0.001, "charged past capacity")
	var run := s.power_step(1000.0, 1.0, true, true, 10.0)
	check(run.share == 1.0 and is_equal_approx(run.charge, 1000.0 - 430.0), "battery didn't cover the draw: %s" % [run])
	# Running flat mid-step: what was left covers part of the draw.
	var low := s.power_step(43.0, 1.0, true, true, 10.0)
	check(low.charge == 0.0 and is_equal_approx(low.share, (8.0 + 4.3) / 51.0), "running flat: %s" % [low])
	# A reactor runs everything, day or night.
	s.add(Vector3i(0, 3, 0), "reactor")
	check(s.power_step(0.0, 0.0, true, true, 1.0).share == 1.0, "a reactor didn't power the ship")
	check(Ship.power_text(0.0, 0.0, 0.4, true) == "SHIP POWER SHORT 40%" and Ship.power_text(cap * 0.5, cap, 1.0, true) == "SHIP BATTERY 50%" and Ship.power_text(0.0, 0.0, 1.0, true) == "SHIP POWER OK", "power readout wrong")
	# Large grid: eight times the draw and store.
	var big := Ship.new()
	big.large = true
	big.add(Vector3i.ZERO, "battery")
	check_near(big.battery_capacity(), 8.0 * float(Ship.BLOCKS.battery.store), 0.001, "large battery")
	# Saves keep the charge; a ship saved before power loads full, and a charge past capacity is cut down.
	var save := SaveData.new()
	save.ships = [{"transform": Transform3D(), "blocks": [[0, 0, 0, "cockpit", 0], [1, 0, 0, "battery", 0]], "h2": 0.0, "power": 1234.0}]
	var back: Dictionary = SaveData.parse(save.to_json())
	check(back.error == "" and is_equal_approx(back.data.ships[0].power, 1234.0), "charge didn't survive a save: %s" % [back])
	var old: Dictionary = JSON.parse_string(save.to_json())
	(old.ships[0] as Dictionary).erase("power")
	back = SaveData.parse(JSON.stringify(old))
	check(back.error == "" and is_equal_approx(back.data.ships[0].power, cap), "an old save's ship didn't load full: %s" % [back])
	old.ships[0].power = cap * 3.0
	check(is_equal_approx(SaveData.parse(JSON.stringify(old)).data.ships[0].power, cap), "charge past capacity kept")
	old.ships[0].power = -1.0
	check(SaveData.parse(JSON.stringify(old)).data == null, "negative charge accepted")


## Short of power with nothing at work that slows (a fresh lander: cockpit, gyro), the readout doesn't
## warn: it shows the battery, or nothing without one. Drills count while flown, refineries while the hold
## has ore, turrets always.
func test_power_readout_warns_only_for_machines_at_work() -> void:
	var lander := _lander()
	check(not lander.machines_working(true, true), "a lander's cockpit and gyro counted as machines")
	check(lander.power_step(0.0, 0.0, true, true, 1.0).share == 0.0, "a flat lander's draw was met")
	check(Ship.power_text(0.0, lander.battery_capacity(), 0.0, false) == "SHIP BATTERY 0%", "a flat lander warned: %s" % Ship.power_text(0.0, lander.battery_capacity(), 0.0, false))
	check(Ship.power_text(0.0, 0.0, 0.0, false) == "", "a ship with no battery and no machines showed a readout")
	var drill := Ship.new()
	drill.add(Vector3i.ZERO, "ship_drill")
	check(drill.machines_working(true, false) and not drill.machines_working(false, true), "a drill works only while flown")
	var refinery := Ship.new()
	refinery.add(Vector3i.ZERO, "ship_refinery")
	check(refinery.machines_working(false, true) and not refinery.machines_working(true, false), "a refinery works only with ore")
	var turret := Ship.new()
	turret.add(Vector3i.ZERO, "turret")
	check(turret.machines_working(false, false), "a turret didn't count as working")
	check(Ship.power_text(0.0, 15000.0, 0.0, true) == "SHIP POWER SHORT 0%", "a flat turret ship didn't warn")
	check(Hints.known("ship_power") and Hints.text("ship_power").contains("Solar") and Hints.text("ship_power").contains("Reactor"), "the ship power hint doesn't say what to build")


## The late power blocks: a fusion reactor makes 450 kW day and night (eightfold on a large grid), a
## supercapacitor stores four batteries' worth, and both run a short ship's machines.
func test_fusion_reactor_and_supercapacitor_power() -> void:
	var s := Ship.new()
	s.add(Vector3i.ZERO, "cockpit")
	s.add(Vector3i(1, 0, 0), "ship_refinery")
	s.add(Vector3i(0, -1, 0), "ship_drill", 3)
	s.add(Vector3i(0, 1, 0), "supercapacitor")
	check_near(s.battery_capacity(), 60000.0, 0.001, "supercapacitor store")
	check(s.power_made(1.0) == 0.0, "a supercapacitor made power")
	# Draining it: 51 kW for 100 s comes out of the 60 000 kJ, the machines run full.
	var run := s.power_step(60000.0, 0.0, true, true, 100.0)
	check(run.share == 1.0 and is_equal_approx(run.charge, 60000.0 - 5100.0), "supercapacitor didn't carry the draw: %s" % [run])
	s.add(Vector3i(0, 2, 0), "battery")
	check_near(s.battery_capacity(), 75000.0, 0.001, "supercapacitor and battery store together")
	s.add(Vector3i(-1, 0, 0), "fusion_reactor")
	check_near(s.power_made(0.0), 450.0, 0.001, "fusion reactor output at night")
	var fused := s.power_step(0.0, 0.0, true, true, 10.0)
	check(fused.share == 1.0 and is_equal_approx(fused.charge, (450.0 - 51.0) * 10.0), "a fusion reactor didn't run and charge the ship: %s" % [fused])
	var big := Ship.new()
	big.large = true
	big.add(Vector3i.ZERO, "fusion_reactor")
	big.add(Vector3i(1, 0, 0), "supercapacitor")
	check_near(big.power_made(0.0), 8.0 * 450.0, 0.001, "large fusion reactor")
	check_near(big.battery_capacity(), 8.0 * 60000.0, 0.001, "large supercapacitor")
	# Saves cap a supercapacitor ship's charge at its store, not a battery's.
	var save := SaveData.new()
	save.ships = [{"transform": Transform3D(), "blocks": [[0, 0, 0, "cockpit", 0], [1, 0, 0, "supercapacitor", 0]], "h2": 0.0, "power": 50000.0}]
	var back: Dictionary = SaveData.parse(save.to_json())
	check(back.error == "" and is_equal_approx(back.data.ships[0].power, 50000.0), "a supercapacitor's charge didn't survive a save: %s" % [back])


## Dust storms cut ship solar as they cut the base's: the panel gets the storm-cut sunlight.
func test_storm_cuts_ship_solar() -> void:
	var s := Ship.new()
	s.add(Vector3i.ZERO, "ship_solar")
	check_near(s.power_made(VoidWeather.sunlight(1.0, 0.0)), 8.0, 0.001, "clear noon")
	check_near(s.power_made(VoidWeather.sunlight(1.0, 1.0)), 8.0 * (1.0 - VoidWeather.STORM_SOLAR_LOSS), 0.001, "full storm noon")
	check_near(VoidWeather.sunlight(0.5, 0.5), 0.5 * (1.0 - VoidWeather.STORM_SOLAR_LOSS * 0.5), 0.001, "half storm, half light")
	check(VoidWeather.sunlight(0.0, 1.0) == 0.0, "storm at night made light")


## Stations' gaps: a large-only assembler makes the constructor's and assembler's recipes from the cargo,
## drawing power only while it works; a docked ship loads from the station's cargo; saves keep what the
## assembler makes, and saves from before it make nothing.
func test_station_assembler_and_loading() -> void:
	var small := Ship.new()
	var station := Ship.new()
	station.large = true
	check(not small.fits("station_assembler") and station.fits("station_assembler"), "the station assembler isn't large-grid only")
	check(Ship.assembles().has("plate") and Ship.assembles().has("circuit") and not Ship.assembles().has("iron_ingot"), "assembler recipes wrong: %s" % [Ship.assembles()])
	station.add(Vector3i.ZERO, "station_assembler")
	station.add(Vector3i(1, 0, 0), "station_assembler")
	check(station.assemblers() == 2, "counted %d assemblers" % station.assemblers())
	check(station.power_drawn(false, false, false) == 0.0, "an idle assembler drew power")
	check_near(station.power_drawn(false, false, true), -2.0 * float(Ship.BLOCKS.station_assembler.power) * 8.0, 0.001, "working assemblers' draw")
	check(station.power_step(0.0, 1.0, false, false, 1.0, true).share == 0.0, "assemblers ran with no power")
	check(not Ship.assemblable({"iron_ingot": 1}, "") and Ship.assemblable({"iron_ingot": 1}, "plate") and not Ship.assemblable({}, "plate"), "assemblable wrong")
	var hold := Ship.assemble({"iron_ingot": 3, "stone": 5}, "plate", 2)
	check(hold == {"iron_ingot": 1, "stone": 5, "plate": 4}, "two plate batches gave %s" % [hold])
	check(Ship.assemble({"iron_ingot": 1}, "plate", 4) == {"plate": 2}, "assembled past what the hold pays for")
	# Loading from the station: one item's stock, or everything, as far as the ship's hold has room.
	var st_hold := {"iron_ingot": 30, "plate": 50}
	check(Ship.station_load({"stone": 90}, st_hold, 100, "plate") == {"plate": 10}, "loading plate past the hold's room")
	check(Ship.station_load({}, st_hold, 100, "") == {"iron_ingot": 30, "plate": 50}, "loading everything")
	check(Ship.station_load({}, st_hold, 100, "glass").is_empty(), "loaded what the station hasn't")
	# Saves keep what the assembler makes; older saves make nothing; an unknown recipe is refused.
	var save := SaveData.new()
	save.ships = [{"transform": Transform3D(), "blocks": [[0, 0, 0, "station_assembler", 0]], "h2": 0.0, "large": true, "assembly": "circuit"}]
	var back: Dictionary = SaveData.parse(save.to_json())
	check(back.error == "" and back.data.ships[0].assembly == "circuit", "assembly didn't survive a save: %s" % [back])
	var old: Dictionary = JSON.parse_string(save.to_json())
	(old.ships[0] as Dictionary).erase("assembly")
	back = SaveData.parse(JSON.stringify(old))
	check(back.error == "" and back.data.ships[0].assembly == "", "an old save's ship assembles: %s" % [back])
	old.ships[0].assembly = "iron_ingot"
	check(SaveData.parse(JSON.stringify(old)).error != "", "an assembler recipe it can't make loaded")
	# A queue: assemblers work down it, skipping what the hold can't pay for; a save keeps it.
	var q := Ship.toggle_assembly("", "plate")
	q = Ship.toggle_assembly(q, "circuit")
	check(Ship.assembly_queue(q) == PackedStringArray(["plate", "circuit"]), "queue: %s" % q)
	check(Ship.next_assembly({"iron_ingot": 1}, q) == "plate", "first payable recipe not first")
	check(Ship.next_assembly({}, q) == "", "assembled from an empty hold")
	check(Ship.assembly_queue(Ship.toggle_assembly(q, "plate")) == PackedStringArray(["circuit"]), "toggling a queued recipe didn't take it out")
	check(Ship.toggle_assembly(q, "") == "", "\"\" didn't clear the queue")
	var full := ""
	for r: String in Ship.assembles().slice(0, Ship.ASSEMBLY_QUEUE + 1):
		full = Ship.toggle_assembly(full, r)
	check(Ship.assembly_queue(full).size() == Ship.ASSEMBLY_QUEUE, "queue grew past its cap")
	old.ships[0].assembly = q
	back = SaveData.parse(JSON.stringify(old))
	check(back.error == "" and back.data.ships[0].assembly == q, "a queue didn't survive a save: %s" % [back])
	old.ships[0].assembly = "plate,iron_ingot"
	check(SaveData.parse(JSON.stringify(old)).error != "", "a queue with a recipe it can't make loaded")


func test_station_unload_and_tank_feed() -> void:
	# Unloading a docked ship into the station: one item, or everything but turret bolts, up to its room.
	var hold := {"iron_ore": 40, "plate": 20, "iron_bolt": 30}
	check(Ship.station_unload(hold, {}, 1000, "") == {"iron_ore": 40, "plate": 20}, "unloading everything took bolts or missed items")
	check(Ship.station_unload(hold, {}, 1000, "iron_bolt") == {"iron_bolt": 30}, "unloading bolts by name")
	check(Ship.station_unload(hold, {"stone": 90}, 100, "plate") == {"plate": 10}, "unloaded past the station's room")
	check(Ship.station_unload(hold, {}, 100, "glass").is_empty(), "unloaded what the hold hasn't")
	# A station with no cockpit feeds its tanks from its cargo, one cell and one canister a cycle, while they fit.
	var feed := Ship.tank_feed({"hydrogen_cell": 3, "oxygen_canister": 2}, 0.0, 2000.0, 0.0, 100.0, 500.0, 40.0)
	check(feed == {"cells": 1, "canisters": 1}, "an empty station fed %s" % [feed])
	feed = Ship.tank_feed({"hydrogen_cell": 3, "oxygen_canister": 2}, 1600.0, 2000.0, 80.0, 100.0, 500.0, 40.0)
	check(feed == {"cells": 0, "canisters": 0}, "fed past the tanks' room: %s" % [feed])
	check(Ship.tank_feed({}, 0.0, 2000.0, 0.0, 100.0, 500.0, 40.0) == {"cells": 0, "canisters": 0}, "fed from an empty hold")
