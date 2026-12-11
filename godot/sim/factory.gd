## The factory, Satisfactory-style but on the build grid: miners beside deposits produce ore; belts carry
## items cell to cell; machines take from behind and put out in front; chests collect. Runs on a fixed
## step, independent of rendering and of where you are, so a factory you left keeps working. Pure.
class_name Factory
extends RefCounted

## The simulation's step (seconds).
const STEP := 0.05
## Belt speed in cells per second, and the gap kept between items (cells): 1 item per second per belt.
const BELT_SPEED := 0.5
const BELT_GAP := 0.5
## Belt tiers: kind -> speed (cells per second); the gap stays, so a fast belt carries twice as much.
const BELT_SPEEDS := {"belt": BELT_SPEED, "fast_belt": BELT_SPEED * 2.0, "rapid_belt": BELT_SPEED * 4.0}
## Directions a piece can face: north (-z), east (+x), south (+z), west (-x).
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
## A machine holds at most this many of an item waiting to go out.
const OUT_CAP := 10

## kind -> {recipes (ids it can run; empty for miners and chests), seconds per craft, power kW}
const MACHINES := {
	"miner": {"recipes": [], "seconds": 2.0, "power": 6.0},
	# Faster miners that also reach harder deposits (MINER_TIER).
	"miner_2": {"recipes": [], "seconds": 1.0, "power": 15.0},
	"miner_3": {"recipes": [], "seconds": 0.5, "power": 30.0},
	"smelter_m": {"recipes": ["iron_ingot", "copper_ingot", "glass", "steel", "aluminium_ingot", "nickel_ingot"], "seconds": 2.0, "power": 8.0},
	"constructor": {"recipes": ["plate", "wire", "rod", "screw", "biofuel"], "seconds": 2.0, "power": 6.0},
	"assembler": {"recipes": ["circuit", "ration", "rotor", "frame", "heat_sink", "board", "magnet", "stator", "composite_plate", "cooling_system", "insulated_cable", "servo", "sensor", "capacitor"], "seconds": 4.0, "power": 12.0},
	# Heavier crafters: the foundry pours steel twice as fast as the smelter; the manufacturer builds the
	# parts made of parts.
	"foundry": {"recipes": ["steel", "titanium_ingot", "iridium_ingot", "titanium_alloy", "cobalt_steel", "alclad"], "seconds": 1.0, "power": 16.0},
	"manufacturer": {"recipes": ["motor", "computer", "supercomputer", "heavy_frame", "turbo_motor", "radio_module", "plutonium_rod", "ballistic_plate", "ai_core", "plasma_nozzle", "control_unit", "hull_casing"], "seconds": 6.0, "power": 30.0},
	# Refining (v11 J7): the refinery turns resin to plastic and sulphur with ice to acid; the packager
	# fills canisters: biofuel in plastic, hydrogen and oxygen from ice.
	"refinery": {"recipes": ["plastic", "acid", "silicon"], "seconds": 3.0, "power": 25.0},
	"packager": {"recipes": ["packaged_fuel", "hydrogen_cell", "oxygen_canister"], "seconds": 2.0, "power": 10.0},
	# The late-game chain (v11 J8): the blender mixes dry chemistry (no fluids), the converter turns surplus
	# ore into rare and spent rods into plutonium, the particle accelerator makes the exotic goods at a
	# great draw of power, and the encoder decodes the Holders' relics into their tech.
	"blender": {"recipes": ["coolant", "polymer", "carbon_fibre", "superconductor", "nutrient_gel"], "seconds": 4.0, "power": 35.0},
	"converter": {"recipes": ["convert_cobalt", "convert_titanium", "rare_earth", "plutonium"], "seconds": 5.0, "power": 50.0},
	"accelerator": {"recipes": ["exotic_matter", "antimatter_cell", "plasma_lens"], "seconds": 10.0, "power": 250.0},
	"encoder": {"recipes": ["holder_cipher", "quantum_chip", "quantum_chip_wyrm", "holder_core", "holder_core_ember"], "seconds": 8.0, "power": 60.0},
	# Rime's own machine (v11 world notes): built only on Rime, where the cold cools for free.
	"cryo_plant": {"recipes": ["cryo_coolant", "cryo_superconductor", "cryo_cable"], "seconds": 3.0, "power": 20.0},
	"chest": {"recipes": [], "seconds": 0.0, "power": 0.0},
	"big_chest": {"recipes": [], "seconds": 0.0, "power": 0.0},
	# Takes anything off the belts and pays credits for it (see Sink).
	"sink": {"recipes": [], "seconds": 0.0, "power": 15.0},
	# Takes parts handed in by hand towards the next milestone (see Milestones); belts don't feed it.
	"terminal": {"recipes": [], "seconds": 0.0, "power": 1.0},
	"beacon": {"recipes": [], "seconds": 0.0, "power": 1.0},
	# Routing: take from any side; a merger puts out in front, a splitter takes turns front, left, right.
	"splitter": {"recipes": [], "seconds": 0.0, "power": 0.0},
	"merger": {"recipes": [], "seconds": 0.0, "power": 0.0},
	# A conveyor lift (v11 J9): stands on one storey and reaches the next one up. What a belt brings it from
	# behind on either storey leaves in front on the other (see LIFT_CAP and _lift).
	"lift": {"recipes": [], "seconds": 0.0, "power": 2.0},
	# Takes in from belts what it will send away; puts out in front what arrived from other worlds.
	"landing_pad": {"recipes": [], "seconds": 0.0, "power": 2.0},
	# Generators make power instead (GENERATORS).
	"fuel_generator": {"recipes": [], "seconds": 0.0, "power": 0.0},
	"fission_plant": {"recipes": [], "seconds": 0.0, "power": 0.0},
}
## Generators burn fuel fed by belt or by hand: kind -> {kw while burning, fuels {item: seconds one
## burns}, waste: what each fuel leaves behind, which must be carried off or the plant stops}.
## shortcut: a generator burns at full rate whatever the demand; throttle by load if fuel runs short too fast.
const GENERATORS := {
	"fuel_generator": {"kw": 60.0, "fuels": {"hydrogen_cell": 40.0, "biofuel": 30.0, "packaged_fuel": 120.0, "fusion_cell": 400.0, "antimatter_cell": 2400.0}},
	"fission_plant": {"kw": 400.0, "fuels": {"fuel_rod": 600.0, "plutonium_rod": 1800.0}, "waste": "spent_rod"},
}
## Stores (chests) and how many items each holds.
const STORE_CAP := {"chest": 200, "big_chest": 1000}
## A generator holds this many of each fuel waiting.
const FUEL_CAP := 10
## Routers hold this many items in passing, and a lift this many on their way up and down together.
const ROUTER_CAP := 2
const LIFT_CAP := 4
## Pieces that stand only on the ground storey: miners dig the deposit under them, the generator sits on
## its vent, the turbine and the Beacon are too tall for a storey. A landing pad may stand on a roof-top
## storey too: its rockets go up and land there, and its cargo goes out onto that storey's belts.
const GROUND_ONLY: Array[String] = ["miner", "miner_2", "miner_3", "geothermal", "wind_turbine", "beacon"]


## Every landing pad on every storey: [{cell, level, machine}], the ground's first, then by cell.
func pads() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var levels: Array = storeys().keys()
	levels.sort()
	for level: int in levels:
		var f := storey(level)
		var cells: Array = f.machines.keys()
		cells.sort()
		for cell: Vector2i in cells:
			if f.machines[cell].kind == "landing_pad":
				out.append({"cell": cell, "level": level, "machine": f.machines[cell]})
	return out
## Catching up runs the real factory this long, then goes by its measured rate (seconds); at most a
## day is caught up.
const CATCH_UP_SETTLE := 600.0
const CATCH_UP_MAX := 86400.0
## One battery stores this much energy (kJ, i.e. kW·s): a small base through a night.
const BATTERY_KJ := 3000.0

## Power sources: kind -> kW at full output (solar by daylight, wind by the air's pressure, geothermal
## always, standing on a sulphur vent).
const SOURCES := {"solar_panel": 8.0, "wind_turbine": 20.0, "geothermal": 45.0}
## Terraforming machines draw power too (kW), and work at the share that's met.
const TERRAFORM_POWER := {"heater": 10.0, "vent": 15.0, "algae_generator": 8.0, "vegetube": 4.0, "tree_spreader": 12.0, "heater_2": 40.0, "vent_2": 50.0, "fusion_heater": 120.0,
	"heater_3": 160.0, "vent_3": 180.0, "biodome": 50.0, "insect_hive": 70.0, "fish_farm": 90.0, "animal_feeder": 110.0, "sunshade": 30.0}
## Which ore a miner digs beside each kind of deposit.
const ORE_OF := {"rock": "stone", "iron": "iron_ore", "copper": "copper_ore", "ice": "ice", "sulphur": "sulphur", "silica": "silica", "aluminium": "aluminium_ore", "deuterium": "deuterium", "uranium": "uranium_ore",
	"cobalt": "cobalt_ore", "meteor": "meteor_iron", "crystal": "frost_crystal", "titanium": "titanium_ore", "resin": "resin", "fungus": "biofiber",
	"nickel": "nickel_ore", "iridium": "iridium_ore", "helium": "helium3"}
## Each miner's tier: it digs deposits up to that tool tier (Nodes.KINDS tier).
const MINER_TIER := {"miner": 1, "miner_2": 2, "miner_3": 3}


static func is_miner(kind: String) -> bool:
	return MINER_TIER.has(kind)


## Whether miner `kind` can dig a deposit of node kind `node`.
static func digs(kind: String, node: String) -> bool:
	return ORE_OF.has(node) and int(Nodes.KINDS[node].tier) <= int(MINER_TIER[kind])
## A miner must stand this close to a deposit (metres).
const MINER_REACH := 6.0


## kW from the sources built ({kind: count}), at a daylight (0 … 1) and pressure share (0 … 1).
static func supply(sources: Dictionary, daylight: float, wind: float) -> float:
	var kw := 0.0
	for kind: String in sources:
		kw += source_kw(kind, daylight, wind) * int(sources[kind])
	return kw


## kW one source of `kind` makes now.
static func source_kw(kind: String, daylight: float, wind: float) -> float:
	match kind:
		"solar_panel":
			return SOURCES.solar_panel * daylight
		"wind_turbine":
			return SOURCES.wind_turbine * (0.25 + 0.75 * wind)
	return float(SOURCES[kind])


## The share of demand met: 1 with enough power (or none needed), less when short.
static func power_share(supplied: float, demanded: float) -> float:
	return 1.0 if demanded <= 0.0 else clampf(supplied / demanded, 0.0, 1.0)

## Cell -> {dir, speed, items: [{id, pos}]}
var belts := {}
## Cell -> {kind, dir, recipe, ore (miners), input {id: n}, output {id: n}, progress}
var machines := {}
var _carry := 0.0
## The upper storeys' factories (level -> Factory), each a grid of its own run by this one, the ground
## storey's; lifts carry items between them. Empty until something is built up there.
var floors := {}
## Lifts standing on the storey below, by the cell they rise through here (the same dicts as in the
## lower storey's machines): a belt here that runs into one sends its item down.
var _lift_tops := {}
## Credits the sink has paid since they were last collected (Main adds them to the save).
var credits := 0
## Items made or dug since the counter was last read: {id: n}.
var produced := {}


func add_belt(cell: Vector2i, dir: int, speed: float = BELT_SPEED, level := 0) -> void:
	storey(level).belts[cell] = {"dir": dir, "speed": speed, "items": []}


## The factory of storey `level` (0 is this one, the ground's), made when first asked for.
func storey(level: int) -> Factory:
	if level == 0:
		return self
	if not floors.has(level):
		floors[level] = Factory.new()
	return floors[level]


## Every storey's factory, by level, the ground's first.
func storeys() -> Dictionary:
	var out := {0: self}
	for level: int in floors:
		out[level] = floors[level]
	return out


## The machine at `cell` on storey `level`, or {} where there is none (the same dict, to change it).
func machine_at(cell: Vector2i, level := 0) -> Dictionary:
	if level != 0 and not floors.has(level):
		return {}
	return storey(level).machines.get(cell, {})


## What a landing pad can be set to load: ores, and everything the factory's machines make.
static func cargo_items() -> Array[String]:
	var out: Array[String] = []
	for ore: String in ORE_OF.values():
		if not out.has(ore):
			out.append(ore)
	for kind: String in MACHINES:
		for r: String in MACHINES[kind].recipes:
			for id: String in Recipes.DEFS[r].out:
				if not out.has(id):
					out.append(id)
	return out


## A machine facing `dir`: it takes from the cell behind and puts out to the cell in front. `ore` is what
## a miner digs; `recipe` what a crafter makes.
## On storey `level`; a lift also reaches into the storey above. A lift's input holds what goes up, its
## output what comes down.
func add_machine(cell: Vector2i, kind: String, dir: int, recipe := "", ore := "", level := 0) -> void:
	assert(MACHINES.has(kind), "unknown machine %s" % kind)
	assert(recipe == "" or (MACHINES[kind].recipes as Array).has(recipe), "%s can't make %s" % [kind, recipe])
	var m := {"kind": kind, "dir": dir, "recipe": recipe, "ore": ore, "input": {}, "output": {}, "progress": 0.0}
	storey(level).machines[cell] = m
	if kind == "lift":
		storey(level + 1)._lift_tops[cell] = m


## Take a piece out (on storey `level`); whatever it held is returned so it isn't lost.
func remove(cell: Vector2i, level := 0) -> Dictionary:
	var f := storey(level)
	if f.machines.has(cell) and f.machines[cell].kind == "lift":
		storey(level + 1)._lift_tops.erase(cell)
	if level != 0:
		return f.remove(cell)
	var held := {}
	if belts.has(cell):
		for item: Dictionary in belts[cell].items:
			held[item.id] = int(held.get(item.id, 0)) + 1
		belts.erase(cell)
	if machines.has(cell):
		var m: Dictionary = machines[cell]
		held = Inventory.merge(Inventory.merge(held, m.input), m.output)
		machines.erase(cell)
	return held


## Power the burning generators make (kW), by kind.
func generated() -> Dictionary:
	var out := {}
	for f: Factory in storeys().values():
		for cell: Vector2i in f.machines:
			var m: Dictionary = f.machines[cell]
			if GENERATORS.has(m.kind) and float(m.get("burn", 0.0)) > 0.0:
				out[m.kind] = float(out.get(m.kind, 0.0)) + float(GENERATORS[m.kind].kw)
	return out


## Power the machines draw (kW), by kind.
func demand_by_kind() -> Dictionary:
	var out := {}
	for f: Factory in storeys().values():
		for cell: Vector2i in f.machines:
			var kind: String = f.machines[cell].kind
			if float(MACHINES[kind].power) > 0.0:
				out[kind] = float(out.get(kind, 0.0)) + float(MACHINES[kind].power)
	return out


## Total power the running machines draw (kW).
func demand() -> float:
	var kw := 0.0
	for f: Factory in storeys().values():
		for cell: Vector2i in f.machines:
			kw += float(MACHINES[f.machines[cell].kind].power)
	return kw


## Advance by `dt` seconds in fixed steps; `power` 0 … 1 is the share of demand that's met.
func run(dt: float, power: float = 1.0) -> void:
	_carry += dt
	while _carry >= STEP:
		_carry -= STEP
		_tick(STEP, power)
		for level: int in floors:
			var f: Factory = floors[level]
			f._tick(STEP, power)
			credits += f.credits
			f.credits = 0
			produced = Inventory.merge(produced, f.produced)
			f.produced = {}
		for level: int in storeys():
			var f := storey(level)
			for cell: Vector2i in f.machines:
				if f.machines[cell].kind == "lift":
					_lift(cell, f.machines[cell], level)


func _tick(dt: float, power: float) -> void:
	for cell: Vector2i in machines:
		if machines[cell].kind == "lift":
			continue
		if GENERATORS.has(machines[cell].kind):
			_burn(machines[cell], dt)
		else:
			_work(machines[cell], dt * power)
		_push_out(cell, machines[cell])
	for cell: Vector2i in belts:
		_move(cell, belts[cell], dt)


func _work(m: Dictionary, dt: float) -> void:
	var def: Dictionary = MACHINES[m.kind]
	if is_store(m.kind) or m.kind in ["landing_pad", "terminal", "beacon"]:
		return
	if m.kind == "sink":
		for id: String in m.input:
			credits += Sink.value(id) * int(m.input[id])
		m.input = {}
		return
	if m.kind in ["splitter", "merger"]:
		# Routers pass what they took straight to their way out.
		m.output = Inventory.merge(m.output, m.input)
		m.input = {}
		return
	if is_miner(m.kind):
		if m.ore == "" or Inventory.count(m.output, m.ore) >= OUT_CAP:
			return
		m.progress += dt / float(def.seconds)
		if m.progress >= 1.0:
			m.progress -= 1.0
			m.output = Inventory.add(m.output, m.ore, 1)
			produced[m.ore] = int(produced.get(m.ore, 0)) + 1
		return
	if m.recipe == "":
		return
	var r: Dictionary = Recipes.DEFS[m.recipe]
	var made: String = r.out.keys()[0]
	if not Inventory.can_afford(m.input, r.in) or Inventory.count(m.output, made) >= OUT_CAP:
		return
	m.progress += dt / float(def.seconds)
	if m.progress >= 1.0:
		m.progress = 0.0
		m.input = Inventory.pay(m.input, r.in)
		m.output = Inventory.merge(m.output, r.out)
		produced = Inventory.merge(produced, r.out)


## A generator burns down its fuel, then takes the next from its input (leaving waste, if it makes any);
## with its waste backed up it stops.
func _burn(m: Dictionary, dt: float) -> void:
	m["burn"] = maxf(0.0, float(m.get("burn", 0.0)) - dt)
	if float(m.burn) > 0.0:
		return
	var g: Dictionary = GENERATORS[m.kind]
	var waste: String = g.get("waste", "")
	if waste != "" and Inventory.count(m.output, waste) >= OUT_CAP:
		return
	for fuel: String in g.fuels:
		if Inventory.count(m.input, fuel) > 0:
			m.input = Inventory.pay(m.input, {fuel: 1})
			m.burn = float(g.fuels[fuel])
			if waste != "":
				m.output = Inventory.add(m.output, waste, 1)
				produced[waste] = int(produced.get(waste, 0)) + 1
			return


## One finished item at a time onto the belt in front (a splitter tries front, left, right in turn), if
## there's room at its start.
func _push_out(cell: Vector2i, m: Dictionary) -> void:
	if m.output.is_empty():
		return
	var ways: Array[int] = [int(m.dir)]
	if m.kind == "splitter":
		var turn := int(m.get("turn", 0))
		ways = []
		for i in 3:
			ways.append((int(m.dir) + [0, 3, 1][(turn + i) % 3]) % 4)
	for way in ways:
		var front: Vector2i = cell + DIRS[way]
		if not belts.has(front) or not _room_at_start(belts[front]) or (int(belts[front].dir) + 2) % 4 == way:
			continue
		_put_on(belts[front], m)
		if m.kind == "splitter":
			m["turn"] = (int(m.get("turn", 0)) + 1) % 3
		return


func _put_on(belt: Dictionary, m: Dictionary, from := "output") -> void:
	var id: String = (m[from] as Dictionary).keys()[0]
	m[from] = Inventory.pay(m[from], {id: 1})
	(belt.items as Array).push_back({"id": id, "pos": 0.0})


## A lift on storey `level` at `cell`: what came up (its input) goes onto the belt in front of it on the
## storey above, what came down (its output) onto the belt in front of it here, when there's room.
## shortcut: items ride the lift in no time; give it a travel time if lifts feel too fast.
func _lift(cell: Vector2i, m: Dictionary, level: int) -> void:
	var front: Vector2i = cell + DIRS[int(m.dir)]
	for way: Array in [["input", level + 1], ["output", level]]:
		if (m[way[0]] as Dictionary).is_empty() or not (way[1] == 0 or floors.has(way[1])):
			continue
		var belt: Variant = storey(way[1]).belts.get(front)
		if belt != null and _room_at_start(belt) and (int(belt.dir) + 2) % 4 != int(m.dir):
			_put_on(belt, m, way[0])


func _room_at_start(belt: Dictionary) -> bool:
	for item: Dictionary in belt.items:
		if float(item.pos) < BELT_GAP:
			return false
	return true


## Items slide along; the one at the end hands off to the belt, machine or chest in front, or waits.
func _move(cell: Vector2i, belt: Dictionary, dt: float) -> void:
	var items: Array = belt.items
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.pos) > float(b.pos))
	var limit := 1.0
	var handed := -1
	for i in items.size():
		var item: Dictionary = items[i]
		item.pos = minf(float(item.pos) + float(belt.speed) * dt, limit)
		if i == 0 and float(item.pos) >= 1.0 and _hand_off(cell + DIRS[belt.dir], belt.dir, item.id):
			handed = i
			continue
		limit = float(item.pos) - BELT_GAP
	if handed >= 0:
		items.remove_at(handed)


func _hand_off(target: Vector2i, from_dir: int, id: String) -> bool:
	if belts.has(target):
		var next: Dictionary = belts[target]
		# A belt facing straight back can't take it.
		if (int(next.dir) + 2) % 4 == from_dir or not _room_at_start(next):
			return false
		(next.items as Array).push_back({"id": id, "pos": 0.0})
		return true
	if machines.has(target):
		var m: Dictionary = machines[target]
		if not _accepts(m, id):
			return false
		m.input = Inventory.add(m.input, id, 1)
		return true
	# Into the top of a lift from the storey below: it goes down.
	if _lift_tops.has(target):
		var lift: Dictionary = _lift_tops[target]
		if not _accepts(lift, id):
			return false
		lift.output = Inventory.add(lift.output, id, 1)
		return true
	return false


func _accepts(m: Dictionary, id: String) -> bool:
	if is_store(m.kind):
		return _held(m.input) < int(STORE_CAP[m.kind])
	if m.kind == "sink":
		return true
	# A pad set to load one item still takes the hydrogen cells it flies on.
	if m.kind == "landing_pad":
		var only: String = m.get("filter", "")
		return only == "" or id == only or id == "hydrogen_cell"
	if m.kind in ["splitter", "merger"]:
		return _held(m.input) + _held(m.output) < ROUTER_CAP
	if m.kind == "lift":
		return _held(m.input) + _held(m.output) < LIFT_CAP
	if GENERATORS.has(m.kind):
		return takes_fuel(m.kind, id) and Inventory.count(m.input, id) < FUEL_CAP
	if m.recipe == "":
		return false
	var need: Dictionary = Recipes.DEFS[m.recipe].in
	return need.has(id) and Inventory.count(m.input, id) < int(need[id]) * 2 + 2


static func is_store(kind: String) -> bool:
	return STORE_CAP.has(kind)


## What a hand at machine `kind` takes (E): a chest's holding, anything else's finished goods (a smelter
## with nothing carrying its ingots off stops at OUT_CAP until they're taken).
static func take_slot(kind: String) -> String:
	return "input" if is_store(kind) else "output"


static func takes_fuel(kind: String, id: String) -> bool:
	return GENERATORS.has(kind) and (GENERATORS[kind].fuels as Dictionary).has(id)


static func _held(inv: Dictionary) -> int:
	var n := 0
	for id: String in inv:
		n += int(inv[id])
	return n


## Battery charge after `dt` seconds: surplus (kW) charges, a deficit drains; returns
## {charge, share} where share is the part of demand met after the batteries helped.
static func batteries(charge: float, capacity: float, supplied: float, demanded: float, dt: float) -> Dictionary:
	var surplus := supplied - demanded
	if surplus >= 0.0:
		return {"charge": minf(capacity, charge + surplus * dt), "share": 1.0}
	var need := -surplus * dt
	# Covered in full: exactly 1.0, as supplied + drawn / dt can come back a hair under demand.
	if charge >= need:
		return {"charge": charge - need, "share": 1.0}
	var drawn := minf(charge, need)
	var met := supplied + drawn / dt if dt > 0.0 else supplied
	return {"charge": charge - drawn, "share": power_share(met, demanded)}


## Catch up after `seconds` away: run the real thing long enough to settle, measure what lands in chests
## and pads at the steady rate, and add that rate for the rest of the time (up to a day).
func catch_up(seconds: float, power: float = 1.0) -> void:
	var settle := minf(seconds, CATCH_UP_SETTLE)
	run(settle * 0.5, power)
	if seconds <= settle:
		run(settle * 0.5, power)
		return
	var before := _stored()
	run(settle * 0.5, power)
	var after := _stored()
	var rest := minf(seconds, CATCH_UP_MAX) - settle
	var scale := rest / (settle * 0.5)
	for spot: Vector3i in after:
		var m := machine_at(Vector2i(spot.x, spot.z), spot.y)
		var gained := {}
		for id: String in after[spot]:
			var d := int(after[spot][id]) - int((before.get(spot, {}) as Dictionary).get(id, 0))
			if d > 0:
				gained[id] = int(d * scale)
		m.input = Inventory.merge(m.input, gained)


## What chests and pads hold, on every storey: {Vector3i(x, level, z): {item: n}}.
func _stored() -> Dictionary:
	var out := {}
	for level: int in storeys():
		var f := storey(level)
		for cell: Vector2i in f.machines:
			if is_store(f.machines[cell].kind) or f.machines[cell].kind == "landing_pad":
				out[Vector3i(cell.x, level, cell.y)] = (f.machines[cell].input as Dictionary).duplicate()
	return out


## Every item anywhere in the factory (for tests: nothing appears or vanishes).
func census() -> Dictionary:
	var all := {}
	for f: Factory in storeys().values():
		for cell: Vector2i in f.belts:
			for item: Dictionary in f.belts[cell].items:
				all[item.id] = int(all.get(item.id, 0)) + 1
		for cell: Vector2i in f.machines:
			all = Inventory.merge(Inventory.merge(all, f.machines[cell].input), f.machines[cell].output)
	return all
