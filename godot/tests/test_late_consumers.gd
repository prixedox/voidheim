extends TestCase
## Late consumers (v11 J10): the late chain's parts (boards, plastic, supercomputers, heat sinks, titanium
## alloy, cobalt steel and the J8 parts) go into new parts, tier-6 gear, late suit modules and late ship
## blocks, each a step past what it follows.

const PARTS: Array[String] = ["insulated_cable", "servo", "sensor", "capacitor", "ballistic_plate", "ai_core", "plasma_nozzle"]
const GEAR: Array[String] = ["composite_drill", "composite_blade", "plasma_caster", "composite_shield", "composite_suit"]
const MODULES: Array[String] = ["thermal_regulator", "hazmat_filter", "rebreather"]
const BLOCKS: Array[String] = ["composite_armor", "plasma_thruster", "servo_gyro", "supercapacitor", "fusion_reactor", "reinforced_cargo"]


## Every cost in the game, merged: what something asks for.
static func _wanted() -> Dictionary:
	var out := {}
	for r: String in Recipes.DEFS:
		out.merge(Recipes.DEFS[r].in)
	for k: String in Ship.BLOCKS:
		out.merge(Ship.BLOCKS[k].cost)
	for k: String in VoidBuild.PIECES:
		out.merge(VoidBuild.PIECES[k].cost)
	return out


## The parts that had no later consumer now feed a recipe or a ship block past milestone 8 and the packager.
func test_late_parts_have_consumers() -> void:
	var takers := {}
	for id: String in GEAR + MODULES + PARTS + ["shock_bolt"]:
		for item: String in Recipes.DEFS[id].in:
			takers[item] = true
	for k: String in BLOCKS:
		for item: String in Ship.BLOCKS[k].cost:
			takers[item] = true
	for item: String in ["board", "plastic", "supercomputer", "heat_sink", "titanium_alloy", "cobalt_steel", "composite_plate", "carbon_fibre", "polymer", "cooling_system", "superconductor", "alclad", "silicon", "turbo_motor", "heavy_frame", "plasma_lens"]:
		check(takers.has(item), "nothing new takes %s" % item)
	var wanted := _wanted()
	for id: String in PARTS:
		check(Items.exists(id) and Recipes.DEFS.has(id) and wanted.has(id), "%s isn't a made part something wants" % id)


## The new parts come off the assembler and manufacturer, and a factory makes one.
func test_machines_make_the_parts() -> void:
	var made := {}
	for kind: String in Factory.MACHINES:
		for r: String in Factory.MACHINES[kind].recipes:
			made[r] = true
	for id: String in PARTS:
		check(made.has(id), "no machine makes %s" % id)
	var f := Factory.new()
	f.add_machine(Vector2i.ZERO, "assembler", 0, "servo")
	f.machines[Vector2i.ZERO].input = {"motor": 1, "board": 1, "rod": 4}
	f.run(Factory.MACHINES.assembler.seconds + 0.5)
	check(Inventory.count(f.machines[Vector2i.ZERO].output, "servo") == 1, "assembler made no servo: %s" % [f.machines[Vector2i.ZERO]])


## Tier-6 gear beats tier 5 in every slot, and each piece is a craftable item.
func test_tier_six_gear() -> void:
	for id: String in GEAR:
		check(Items.exists(id) and Recipes.DEFS.has(id) and int(Gear.DEFS[id].tier) == 6, "%s isn't tier-6 craftable gear" % id)
	var inv := {"iridium_drill": 1, "iridium_blade": 1, "iridium_shield": 1, "iridium_suit": 1, "rail_caster": 1}
	var top := inv.duplicate()
	for id in GEAR:
		top[id] = 1
	for slot: String in ["drill", "weapon", "ranged", "shield", "suit"]:
		check(Gear.best(top, slot).begins_with("composite") or Gear.best(top, slot) == "plasma_caster", "best %s is %s" % [slot, Gear.best(top, slot)])
	check(Gear.damage({}, "composite_drill") > Gear.damage({}, "iridium_drill") and Gear.damage({}, "composite_blade") > Gear.damage({}, "iridium_blade"), "tier 6 hits no harder")
	check(Gear.armor(top) > Gear.armor(inv) and Gear.insulation(top) > Gear.insulation(inv) and Gear.block_power(top, {}) > Gear.block_power(inv, {}), "tier 6 guards no better")
	check(Ranged.best_bolt({"titanium_bolt": 5, "shock_bolt": 5}) == "shock_bolt", "shock bolts not preferred")
	check(PilotRig.SUIT_COLORS.has("composite_suit"), "the composite suit has no look")
	# Upgrades and repairs come from the recipe, so the new gear upgrades with late parts too.
	check(Gear.upgrade_cost("composite_drill", 2).has("servo") and Gear.repair_cost("composite_suit").has("composite_plate"), "upgrade or repair costs miss the late parts")


## Each late module eases its danger more than the early one it follows.
func test_late_modules() -> void:
	for id: String in MODULES:
		check(Items.exists(id) and Recipes.DEFS.has(id), "%s can't be made" % id)
	check(Modules.chill("thermal_regulator", "HEAT") < Modules.chill("heater_coil", "HEAT") and Modules.chill("thermal_regulator", "COOL") < Modules.chill("heater_coil", "COOL"), "regulator no better than the coil")
	check(Modules.chill("hazmat_filter", "FILTER") < Modules.chill("spore_filter", "FILTER") and Modules.chill("hazmat_filter", "HEAT") == 1.0, "hazmat filter wrong")
	check(Modules.air("rebreather") < Modules.air("air_recycler"), "rebreather saves no more air than the recycler")


## The late ship blocks outdo the early ones they follow, and are in the menu.
func test_late_blocks() -> void:
	for k: String in BLOCKS:
		check(Ship.MENU.has(k), "%s not in the ship menu" % k)
	check(Ship.block_hp("composite_armor") > Ship.block_hp("heavy_armor"), "composite armour no tougher")
	check(float(Ship.BLOCKS.plasma_thruster.thrust) > float(Ship.BLOCKS.hydrogen_thruster.thrust) and not Ship.BLOCKS.plasma_thruster.has("fuel"), "plasma thruster wrong")
	check(Ship.efficiency("plasma_thruster", 0.0) == 1.0 and Ship.efficiency("plasma_thruster", 1.0) == 1.0, "plasma thruster fades in air or vacuum")
	check(float(Ship.BLOCKS.servo_gyro.torque) > float(Ship.BLOCKS.gyro.torque) and float(Ship.BLOCKS.fusion_reactor.power) > float(Ship.BLOCKS.reactor.power), "gyro or reactor no better")
	check(float(Ship.BLOCKS.supercapacitor.store) > float(Ship.BLOCKS.battery.store) and int(Ship.BLOCKS.reinforced_cargo.cargo) > int(Ship.BLOCKS.cargo.cargo), "store or cargo no bigger")
	var s := Ship.new()
	s.add(Vector3i.ZERO, "reinforced_cargo")
	check(s.hold_capacity() == int(Ship.BLOCKS.reinforced_cargo.cargo), "reinforced cargo holds %d" % s.hold_capacity())
