## A ship: blocks on a 2.5 m grid, Space Engineers-style. From the blocks come its mass and centre of
## mass, the thrust it can make along each of its six axes (thrusters push opposite to where their
## nozzles point), the turning its gyroscopes give, its power, and whether it holds together. Pure.
class_name Ship
extends RefCounted

const BLOCK := 2.5
## The six directions, as unit grid vectors; a block's `dir` indexes these.
const AXES: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
## The moon's surface gravity for ships (m/s²); thin, a third of Earth's.
const MOON_GRAVITY := 3.6

## kind -> {name, mass (kg), cost, and per kind: thrust (N), atmosphere use, torque (N·m), power (kW,
## + makes, - uses), cargo (items)}
const BLOCKS := {
	"armor": {"name": "Light Armour", "mass": 600.0, "cost": {"plate": 6}},
	"cockpit": {"name": "Cockpit", "mass": 1200.0, "cost": {"plate": 8, "glass": 6, "circuit": 4}, "power": -1.0},
	"ion_thruster": {"name": "Ion Thruster", "mass": 900.0, "cost": {"plate": 10, "copper_ingot": 8, "circuit": 6}, "thrust": 90000.0, "atmo": "vacuum", "power": -35.0},
	"atmo_thruster": {"name": "Atmospheric Thruster", "mass": 1400.0, "cost": {"plate": 12, "iron_ingot": 10, "wire": 10}, "thrust": 280000.0, "atmo": "air", "power": -30.0},
	"hydrogen_thruster": {"name": "Hydrogen Thruster", "mass": 1100.0, "cost": {"steel": 8, "aluminium_ingot": 6, "circuit": 4}, "thrust": 320000.0, "atmo": "any", "power": 0.0, "fuel": 1.2},
	"gyro": {"name": "Gyroscope", "mass": 1000.0, "cost": {"plate": 6, "steel": 2, "rotor": 2}, "torque": 1500000.0, "power": -5.0},
	"battery": {"name": "Ship Battery", "mass": 800.0, "cost": {"plate": 4, "wire": 8, "sulphur": 6}, "power": 0.0, "store": 15000.0},
	"reactor": {"name": "Small Reactor", "mass": 2000.0, "cost": {"steel": 10, "computer": 2, "heat_sink": 4, "fuel_rod": 2}, "power": 120.0},
	"cargo": {"name": "Cargo Container", "mass": 700.0, "cost": {"plate": 10}, "cargo": 400},
	"hydrogen_tank": {"name": "Hydrogen Tank", "mass": 900.0, "cost": {"plate": 8, "steel": 2}, "store_h2": 4000.0},
	"landing_gear": {"name": "Landing Gear", "mass": 300.0, "cost": {"plate": 4, "iron_ingot": 4}},
	"connector": {"name": "Connector", "mass": 400.0, "cost": {"plate": 6, "steel": 2, "wire": 4}},
	"heavy_armor": {"name": "Heavy Armour", "mass": 2400.0, "cost": {"steel": 6, "plate": 4}, "hp": 900.0},
	"armor_slope": {"name": "Armour Slope", "mass": 350.0, "cost": {"plate": 4}, "hp": 250.0, "turns": true},
	"window": {"name": "Window", "mass": 500.0, "cost": {"glass": 6, "plate": 2}, "hp": 120.0},
	"light": {"name": "Ship Light", "mass": 100.0, "cost": {"glass": 1, "wire": 2, "plate": 1}, "power": -0.5},
	"ship_solar": {"name": "Ship Solar Panel", "mass": 300.0, "cost": {"glass": 4, "wire": 4, "plate": 2}, "solar": 8.0},
	"antenna": {"name": "Antenna", "mass": 300.0, "cost": {"wire": 6, "plate": 2, "circuit": 2}, "power": -1.0},
	"medical_bay": {"name": "Medical Bay", "mass": 1500.0, "cost": {"steel": 4, "glass": 4, "circuit": 4, "plate": 6}, "power": -5.0},
	"ship_drill": {"name": "Ship Drill", "mass": 1300.0, "cost": {"steel": 6, "plate": 4, "motor": 2}, "power": -20.0, "drill": true},
	"ship_refinery": {"name": "Ship Refinery", "mass": 2600.0, "cost": {"steel": 10, "plate": 6, "motor": 2, "heat_sink": 2}, "power": -30.0, "refine": 1},
	"oxygen_tank": {"name": "Oxygen Tank", "mass": 900.0, "cost": {"plate": 8, "steel": 2, "glass": 2}, "store_o2": 300.0},
	"turret": {"name": "Bolt Turret", "mass": 1200.0, "cost": {"steel": 6, "plate": 4, "motor": 1, "computer": 1}, "power": -5.0, "turret": true},
	# Large-grid only: a station's docking port, a refinery running four batches at once, a bulk hold.
	"docking_port": {"name": "Docking Port", "mass": 1500.0, "cost": {"steel": 4, "plate": 4, "motor": 1, "circuit": 2}, "power": -2.0, "large_only": true, "port": true},
	"large_refinery": {"name": "Large Refinery", "mass": 6000.0, "cost": {"steel": 12, "plate": 8, "motor": 3, "heat_sink": 3}, "power": -100.0, "refine": 4, "large_only": true},
	"large_cargo": {"name": "Large Cargo Container", "mass": 1500.0, "cost": {"plate": 16, "steel": 4}, "cargo": 1600, "large_only": true},
	# A station's assembler: makes the constructor's and assembler's recipes from the station's cargo.
	"station_assembler": {"name": "Station Assembler", "mass": 4000.0, "cost": {"steel": 8, "plate": 8, "motor": 2, "circuit": 4}, "power": -60.0, "assemble": true, "large_only": true},
	"wheel": {"name": "Rover Wheel", "mass": 350.0, "cost": {"plate": 3, "iron_ingot": 2, "hide": 2}, "power": -2.0, "wheel": true},
	# Late blocks (v11 J10): the late chain's parts in stronger takes on the early blocks.
	"composite_armor": {"name": "Composite Armour", "mass": 1600.0, "cost": {"composite_plate": 2, "ballistic_plate": 2}, "hp": 2000.0},
	"plasma_thruster": {"name": "Plasma Thruster", "mass": 1500.0, "cost": {"plasma_nozzle": 1, "turbo_motor": 1, "insulated_cable": 6, "titanium_alloy": 4}, "thrust": 600000.0, "atmo": "any", "power": -80.0},
	"servo_gyro": {"name": "Servo Gyroscope", "mass": 1200.0, "cost": {"servo": 4, "cobalt_steel": 2, "board": 2, "magnet": 2}, "torque": 4000000.0, "power": -10.0},
	"supercapacitor": {"name": "Supercapacitor", "mass": 900.0, "cost": {"capacitor": 4, "alclad": 4, "insulated_cable": 4}, "power": 0.0, "store": 60000.0},
	"fusion_reactor": {"name": "Fusion Reactor", "mass": 3000.0, "cost": {"heavy_frame": 1, "ai_core": 1, "cooling_system": 2, "superconductor": 4, "insulated_cable": 8}, "power": 450.0},
	"reinforced_cargo": {"name": "Reinforced Cargo", "mass": 1000.0, "cost": {"alclad": 12, "cobalt_steel": 4, "servo": 2, "heavy_frame": 1}, "cargo": 1200},
}

## The ship build menu: every block, in the order its pages show them, nine to a page.
const MENU: Array[String] = ["armor", "cockpit", "ion_thruster", "atmo_thruster", "hydrogen_thruster", "gyro", "battery", "reactor", "cargo", "hydrogen_tank", "landing_gear", "wheel", "connector", "heavy_armor", "armor_slope", "window", "light", "ship_solar", "antenna", "medical_bay", "ship_drill", "ship_refinery", "oxygen_tank", "turret", "docking_port", "large_refinery", "large_cargo", "station_assembler", "composite_armor", "plasma_thruster", "servo_gyro", "supercapacitor", "fusion_reactor", "reinforced_cargo"]

## A wheel: its suspension reach below the block's centre, spring stiffness per tonne carried, drive
## force and steering torque per wheel.
const WHEEL_REACH := 2.8
## A landing gear locks when it's this close above something (metres from its block's centre), and the
## ship has nearly stopped (m/s).
const GEAR_REACH := 2.0
const GEAR_LOCK_SPEED := 1.0
## Two connectors (or a connector and a docking port) dock when their centres are this close (metres):
## blocks side by side, give or take.
const DOCK_REACH := 3.2
## How far off someone may stand and still weld a ship or use its hold, asked of the host: the base's
## build reach (Main.BUILD_REACH) and 20 m for the ship's size and a peer's lag.
const OP_REACH := 30.0
## A ship drill (its bit points along its `dir`) grinds what lies this far past its block's face (m), at
## this rate (hit points a second); bare ground or asteroid rock gives a stone every GROUND_SECONDS.
const DRILL_REACH := 2.0
const DRILL_DAMAGE := 40.0
const GROUND_SECONDS := 1.5
## A refinery smelts one batch every this many seconds, taking the first of these recipes the hold can pay.
const REFINE_SECONDS := 4.0
const REFINES: Array[String] = ["iron_ingot", "copper_ingot", "aluminium_ingot", "nickel_ingot", "titanium_ingot", "iridium_ingot", "glass"]
## A station assembler makes one of its recipe each this many seconds (the factory assembler's pace).
const ASSEMBLE_SECONDS := 4.0
## A turret fires a bolt from the hold every TURRET_COOLDOWN seconds at the nearest hostile creature it
## can see within TURRET_REACH (m), each bolt hitting for TURRET_DAMAGE times the bolt's own strength.
const TURRET_REACH := 45.0
const TURRET_COOLDOWN := 1.2
const TURRET_DAMAGE := 30.0
## A welder mends this many hit points of a block per plate it uses.
const WELD_PER_PLATE := 100.0
const WHEEL_DRIVE := 6000.0
const WHEEL_STEER := 9000.0

## Large grid: blocks twice as wide (5 m), Space Engineers-style, for stations and carriers. A large
## block weighs, pushes, holds and stores eight times a small one, turns with 32 times the torque, takes
## four times the damage and costs four times as much. A large grid with no thrusters is a station: it
## stays anchored where it was built. Wheels are small-grid only; blocks marked large_only (the docking
## port, large refinery and large cargo) are large-grid only.
const LARGE := 2.0
const LARGE_ONLY_SMALL: Array[String] = ["wheel"]

## Cell -> {kind, dir}; dir (0 … 5, an index into AXES) is which way a thruster's nozzle points.
var blocks := {}
var large := false


func add(cell: Vector3i, kind: String, dir: int = 0) -> void:
	assert(BLOCKS.has(kind), "unknown block %s" % kind)
	blocks[cell] = {"kind": kind, "dir": dir}


## The edge of one block (m).
func cell_size() -> float:
	return BLOCK * (LARGE if large else 1.0)


## How much a block's stat grows on this grid, for a stat that goes with the block's edge to `power`.
func grows(power: int) -> float:
	return pow(LARGE, power) if large else 1.0


## What a block of `kind` costs on this grid.
func block_cost(kind: String) -> Dictionary:
	var out := {}
	for id: String in BLOCKS[kind].cost:
		out[id] = int(BLOCKS[kind].cost[id] * grows(2))
	return out


## Hit points of a block of `kind` on this grid.
func hp(kind: String) -> float:
	return block_hp(kind) * grows(2)


## Whether a block of `kind` may go on this grid.
func fits(kind: String) -> bool:
	return fits_grid(kind, large)


static func fits_grid(kind: String, on_large: bool) -> bool:
	return not (LARGE_ONLY_SMALL.has(kind) if on_large else BLOCKS[kind].get("large_only", false))


## Refinery batches the ship runs each REFINE_SECONDS.
func refine_batches() -> int:
	var n := 0
	for cell: Vector3i in blocks:
		n += int(BLOCKS[blocks[cell].kind].get("refine", 0))
	return n


## What a station assembler can make: the factory constructor's and assembler's recipes.
static func assembles() -> Array:
	return Factory.MACHINES.constructor.recipes + Factory.MACHINES.assembler.recipes


## Station assemblers aboard: each makes one of the chosen recipe a cycle.
func assemblers() -> int:
	var n := 0
	for cell: Vector3i in blocks:
		if BLOCKS[blocks[cell].kind].get("assemble", false):
			n += 1
	return n


## Whether `hold` can pay for one of `recipe` (an assembler recipe, or "" for none chosen).
static func assemblable(hold: Dictionary, recipe: String) -> bool:
	return recipe != "" and Inventory.can_afford(hold, Recipes.DEFS[recipe].in)


## Most recipes a station's assemblers queue at once.
const ASSEMBLY_QUEUE := 4


## The recipes queued in `assembly` (comma-joined, as saved; "" queues none), in order.
static func assembly_queue(assembly: String) -> PackedStringArray:
	var out := PackedStringArray()
	for r in assembly.split(",", false):
		if assembles().has(r) and not out.has(r):
			out.append(r)
	return out


## `assembly` with `recipe` added at its end, or taken out if queued already; "" clears the queue. A full
## queue (ASSEMBLY_QUEUE) takes no more.
static func toggle_assembly(assembly: String, recipe: String) -> String:
	if recipe == "":
		return ""
	var q := assembly_queue(assembly)
	if q.has(recipe):
		q.remove_at(q.find(recipe))
	elif q.size() < ASSEMBLY_QUEUE:
		q.append(recipe)
	return ",".join(q)


## The first queued recipe in `assembly` the `hold` can pay for, "" when none: assemblers work down the
## queue, so one short of its parts doesn't stall the rest.
static func next_assembly(hold: Dictionary, assembly: String) -> String:
	for r in assembly_queue(assembly):
		if assemblable(hold, r):
			return r
	return ""


## The hold after up to `batches` of `recipe`, as many as it can pay for.
static func assemble(hold: Dictionary, recipe: String, batches: int) -> Dictionary:
	var out := hold.duplicate()
	for i in batches:
		if not assemblable(out, recipe):
			break
		out = Inventory.merge(Inventory.pay(out, Recipes.DEFS[recipe].in), Recipes.DEFS[recipe].out)
	return out


## Whether `other` is a station this ship docks at: one with a docking port.
func docks_at(other: Ship) -> bool:
	return other.is_station() and other.has("docking_port")


## A ship docking at a station's port: its hold goes into the station's cargo as far as that has room
## (turret bolts stay aboard), and its hydrogen and air tanks fill from the station's. `ship` and
## `station` are {hold, h2, air} with capacities {cargo, h2_cap, air_cap} alongside; returns both after.
static func dock_supply(ship: Dictionary, station: Dictionary) -> Dictionary:
	var cargo := {}
	for id: String in ship.hold:
		if not Ranged.BOLTS.has(id):
			cargo[id] = ship.hold[id]
	var put := stow(station.hold, cargo, int(station.cargo))
	var h2 := clampf(minf(float(station.h2), float(ship.h2_cap) - float(ship.h2)), 0.0, float(station.h2))
	var air := clampf(minf(float(station.air), float(ship.air_cap) - float(ship.air)), 0.0, float(station.air))
	var s := ship.duplicate()
	var st := station.duplicate()
	s.hold = Inventory.pay(ship.hold, put.stowed)
	st.hold = put.hold
	s.h2 = float(ship.h2) + h2
	st.h2 = float(station.h2) - h2
	s.air = float(ship.air) + air
	st.air = float(station.air) - air
	return {"ship": s, "station": st, "moved": put.stowed, "h2": h2, "air": air}


## A station feeds its own tanks from its cargo, with no cockpit aboard: one hydrogen cell (`per_cell`
## of hydrogen) and one oxygen canister (`per_canister` of air) a cycle, each only while that tank has room
## for all of it. Returns {cells, canisters} to unpack, either 0.
static func tank_feed(hold: Dictionary, h2: float, h2_cap: float, air: float, air_cap: float, per_cell: float, per_canister: float) -> Dictionary:
	var cells := 1 if int(hold.get("hydrogen_cell", 0)) > 0 and h2_cap - h2 >= per_cell else 0
	var canisters := 1 if int(hold.get("oxygen_canister", 0)) > 0 and air_cap - air >= per_canister else 0
	return {"cells": cells, "canisters": canisters}


## What a ship docked at a station unloads into the station's cargo: all it holds of `item`, or with ""
## everything but turret bolts (they stay aboard, as on docking), as far as the station's `capacity`
## leaves room in `station_hold`.
static func station_unload(hold: Dictionary, station_hold: Dictionary, capacity: int, item: String) -> Dictionary:
	var want := {}
	for id: String in hold:
		if (item == "" and not Ranged.BOLTS.has(id)) or id == item:
			want[id] = int(hold[id])
	return stow(station_hold, want, capacity).stowed


## What a ship docked at a station loads from the station's cargo: all it holds of `item`, or with ""
## everything, as far as the ship's `capacity` leaves room in `hold`.
static func station_load(hold: Dictionary, station_hold: Dictionary, capacity: int, item: String) -> Dictionary:
	var want := station_hold.duplicate() if item == "" else {item: int(station_hold.get(item, 0))}
	return stow(hold, want, capacity).stowed


## A station: a large grid with no thrusters, anchored where it stands.
func is_station() -> bool:
	return large and not blocks.values().any(func(b: Dictionary) -> bool: return BLOCKS[b.kind].has("thrust"))


func mass() -> float:
	var m := 0.0
	for c: Vector3i in blocks:
		m += float(BLOCKS[blocks[c].kind].mass)
	return m * grows(3)


## Centre of mass, in metres in the ship's own frame.
func centre_of_mass() -> Vector3:
	var sum := Vector3.ZERO
	var m := 0.0
	for c: Vector3i in blocks:
		var bm: float = BLOCKS[blocks[c].kind].mass
		sum += Vector3(c) * cell_size() * bm
		m += bm
	return sum / m if m > 0.0 else Vector3.ZERO


## How well a thruster works in air of `air` (0 vacuum … 1 a living planet's): ion fades in air, atmospheric
## needs it, hydrogen doesn't care.
static func efficiency(kind: String, air: float) -> float:
	match BLOCKS[kind].get("atmo", "any"):
		"vacuum":
			return lerpf(1.0, 0.25, air)
		"air":
			return smoothstep(0.1, 0.6, air)
	return 1.0


## Hit points of a block (armour is tougher).
static func block_hp(kind: String) -> float:
	return float(BLOCKS[kind].get("hp", 300.0 if kind == "armor" else 150.0))


## Hydrogen the tanks hold at most.
func h2_capacity() -> float:
	var c := 0.0
	for cell: Vector3i in blocks:
		c += float(BLOCKS[blocks[cell].kind].get("store_h2", 0.0))
	return c * grows(3)


## Hydrogen burned per second with every hydrogen thruster at full thrust.
func h2_burn() -> float:
	var b := 0.0
	for cell: Vector3i in blocks:
		b += float(BLOCKS[blocks[cell].kind].get("fuel", 0.0))
	return b * grows(3)


## Force available pushing the ship along each of its six axes (N), indexed like AXES, in air of `air`;
## hydrogen thrusters count only with fuel aboard.
func thrust(air: float, fuelled: bool = true) -> Array[float]:
	var out: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for c: Vector3i in blocks:
		var b: Dictionary = blocks[c]
		var def: Dictionary = BLOCKS[b.kind]
		if def.has("thrust") and (fuelled or not def.has("fuel")):
			# A nozzle pointing -y pushes the ship +y.
			var push := AXES.find(-AXES[int(b.dir)])
			out[push] += float(def.thrust) * efficiency(b.kind, air) * grows(3)
	return out


## Whether it can lift itself off the ground under `gravity` (m/s², ship-up being +y).
func can_lift(gravity: float, air: float) -> bool:
	return thrust(air)[2] > mass() * gravity


func torque() -> float:
	var t := 0.0
	for c: Vector3i in blocks:
		t += float(BLOCKS[blocks[c].kind].get("torque", 0.0))
	return t * grows(5)


## Net power at rest (kW): reactors make it, everything powered uses it (thrusters only when firing).
func power_balance(firing: bool) -> float:
	var p := 0.0
	for c: Vector3i in blocks:
		var def: Dictionary = BLOCKS[blocks[c].kind]
		if def.has("thrust") and not firing:
			continue
		p += float(def.get("power", 0.0))
	return p * grows(3)


## kW the ship's solar panels make at `daylight` (0 … 1).
func solar(daylight: float) -> float:
	var kw := 0.0
	for c: Vector3i in blocks:
		kw += float(BLOCKS[blocks[c].kind].get("solar", 0.0)) * daylight
	return kw * grows(2)


## kW the ship makes at `daylight` (0 … 1): its reactors always, its solar panels by day.
func power_made(daylight: float) -> float:
	var kw := 0.0
	for c: Vector3i in blocks:
		kw += maxf(0.0, float(BLOCKS[blocks[c].kind].get("power", 0.0)))
	return kw * grows(3) + solar(daylight)


## kW the ship draws: every powered block but thrusters (flight stays free of the budget), drills only
## while `drilling` (someone flies it), refineries only while `refining` (the hold has ore) and assemblers
## only while `assembling` (their recipe is chosen and paid for).
func power_drawn(drilling: bool, refining: bool, assembling: bool = false) -> float:
	var kw := 0.0
	for c: Vector3i in blocks:
		var def: Dictionary = BLOCKS[blocks[c].kind]
		if def.has("thrust") or def.get("drill", false) and not drilling or def.get("refine", false) and not refining or def.get("assemble", false) and not assembling:
			continue
		kw += maxf(0.0, -float(def.get("power", 0.0)))
	return kw * grows(3)


## kJ (kW·s) the ship's batteries hold at most.
func battery_capacity() -> float:
	var kj := 0.0
	for c: Vector3i in blocks:
		kj += float(BLOCKS[blocks[c].kind].get("store", 0.0))
	return kj * grows(3)


## One step of `delta` seconds of the ship's power budget, from `charge` kJ in its batteries:
## {charge, share, made, drawn}. What's made beyond the draw charges the batteries; a shortfall comes out of
## them; once they're flat, `share` (0 … 1) is the part of the draw that's met, and drills, refineries,
## assemblers and turrets work that much slower.
func power_step(charge: float, daylight: float, drilling: bool, refining: bool, delta: float, assembling: bool = false) -> Dictionary:
	var made := power_made(daylight)
	var drawn := power_drawn(drilling, refining, assembling)
	var cap := battery_capacity()
	var held := clampf(charge, 0.0, cap)
	var out := {"charge": held, "share": 1.0, "made": made, "drawn": drawn}
	if made >= drawn:
		out.charge = minf(cap, held + (made - drawn) * delta)
		return out
	var need := (drawn - made) * delta
	if held > 0.0 and held >= need:
		out.charge = held - need
		return out
	# The batteries run flat this step: what they had and what's made cover part of the draw.
	out.charge = 0.0
	out.share = clampf((made + (held / delta if delta > 0.0 else 0.0)) / drawn, 0.0, 1.0)
	return out


## Whether a block that slows short of power is at work: a drill while `drilling`, a refinery while
## `refining`, a station assembler while `assembling`, any turret. Short of power with none at work,
## nothing changes but the cockpit's lights.
func machines_working(drilling: bool, refining: bool, assembling: bool = false) -> bool:
	for c: Vector3i in blocks:
		var def: Dictionary = BLOCKS[blocks[c].kind]
		if def.get("turret", false) or def.get("drill", false) and drilling or def.get("refine", false) and refining or blocks[c].kind == "station_assembler" and assembling:
			return true
	return false


## The ship power readout: short of power while its machines are `working`, how much of the draw is met;
## else the batteries' charge; with no batteries, OK while machines work and nothing ("") otherwise.
static func power_text(charge: float, capacity: float, share: float, working: bool) -> String:
	if share < 1.0 and working:
		return "SHIP POWER SHORT %d%%" % floori(share * 100.0)
	if capacity <= 0.0:
		return "SHIP POWER OK" if working else ""
	return "SHIP BATTERY %d%%" % roundi(clampf(charge / capacity, 0.0, 1.0) * 100.0)


## Air the ship holds for the cockpit (suit oxygen): its oxygen tanks, and a rover's own tank.
func air_capacity() -> float:
	var c := Expedition.ROVER_TANK if is_rover() else 0.0
	for cell: Vector3i in blocks:
		c += float(BLOCKS[blocks[cell].kind].get("store_o2", 0.0)) * grows(3)
	return c


## Scrap a block of `kind` leaves when something other than a grinder breaks it: about a piece per
## 600 kg.
static func scrap(kind: String) -> int:
	return maxi(1, roundi(float(BLOCKS[kind].mass) / 600.0))


## Plates a welder needs to mend `wear` hit points.
static func weld_cost(wear: float) -> int:
	return ceili(wear / WELD_PER_PLATE)


## Block wear as the ship sync carries it to guests: flat [x, y, z, hit points, …], whole hit points.
static func pack_wear(wear: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c: Vector3i in wear:
		out.append_array([c.x, c.y, c.z, ceili(float(wear[c]))])
	return out


## Wear read back from `packed` for this ship: only blocks it has, worn by less than their hit points;
## anything else in it is dropped.
func unpack_wear(packed: Variant) -> Dictionary:
	var out := {}
	if not packed is PackedInt32Array or (packed as PackedInt32Array).size() % 4 != 0:
		return out
	var p: PackedInt32Array = packed
	for i in range(0, p.size(), 4):
		var c := Vector3i(p[i], p[i + 1], p[i + 2])
		if blocks.has(c) and p[i + 3] > 0 and float(p[i + 3]) < hp(blocks[c].kind):
			out[c] = float(p[i + 3])
	return out


## Items the cargo containers hold at most.
func hold_capacity() -> int:
	var c := 0
	for cell: Vector3i in blocks:
		c += int(BLOCKS[blocks[cell].kind].get("cargo", 0))
	return int(c * grows(3))


## How many blocks of `kind` are aboard.
func count(kind: String) -> int:
	var n := 0
	for cell: Vector3i in blocks:
		if blocks[cell].kind == kind:
			n += 1
	return n


## The cells holding a block of `kind`.
func cells_of(kind: String) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for cell: Vector3i in blocks:
		if blocks[cell].kind == kind:
			out.append(cell)
	return out


## Items in a hold, all counted alike.
static func held(hold: Dictionary) -> int:
	var n := 0
	for id: String in hold:
		n += int(hold[id])
	return n


## Put as much of `items` in `hold` as `capacity` leaves room for: {hold, stowed, left}.
static func stow(hold: Dictionary, items: Dictionary, capacity: int) -> Dictionary:
	var room := maxi(0, capacity - held(hold))
	var stowed := {}
	var left := {}
	for id: String in items:
		var n := mini(int(items[id]), room)
		room -= n
		if n > 0:
			stowed[id] = n
		if int(items[id]) > n:
			left[id] = int(items[id]) - n
	return {"hold": Inventory.merge(hold, stowed), "stowed": stowed, "left": left}


## The hold after up to `batches` refinery batches, each the first of REFINES it can pay for.
static func refine(hold: Dictionary, batches: int) -> Dictionary:
	var out := hold.duplicate()
	for i in batches:
		var recipe := refinable(out)
		if recipe == "":
			break
		out = Inventory.merge(Inventory.pay(out, Recipes.DEFS[recipe].in), Recipes.DEFS[recipe].out)
	return out


## The first refinery recipe `hold` can pay for, or "".
static func refinable(hold: Dictionary) -> String:
	for recipe: String in REFINES:
		if Inventory.can_afford(hold, Recipes.DEFS[recipe].in):
			return recipe
	return ""


## The cells holding wheels.
func wheels() -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for c: Vector3i in blocks:
		if BLOCKS[blocks[c].kind].get("wheel", false):
			out.append(c)
	return out


## How far along the ship's x axis a pilot stepping out stands (m): clear of its widest block on that side,
## wheels included, with room for the pilot's capsule.
func exit_x() -> float:
	var widest := 0
	for c: Vector3i in blocks:
		widest = maxi(widest, c.x)
	return (widest + 0.5) * cell_size() + 0.8


## A rover: on wheels, with no thrusters to fly.
func is_rover() -> bool:
	return not wheels().is_empty() and not blocks.values().any(func(b: Dictionary) -> bool: return BLOCKS[b.kind].has("thrust"))


## Whether a block of `kind` is aboard.
func has(kind: String) -> bool:
	for c: Vector3i in blocks:
		if blocks[c].kind == kind:
			return true
	return false


func has_cockpit() -> bool:
	for c: Vector3i in blocks:
		if blocks[c].kind == "cockpit":
			return true
	return false


## The pieces the ship falls into: blocks joined face to face. One piece means it holds together.
func pieces() -> Array[Dictionary]:
	var seen := {}
	var out: Array[Dictionary] = []
	for start: Vector3i in blocks:
		if seen.has(start):
			continue
		var piece := {}
		var stack: Array[Vector3i] = [start]
		seen[start] = true
		while not stack.is_empty():
			var c: Vector3i = stack.pop_back()
			piece[c] = blocks[c]
			for a in AXES:
				var n: Vector3i = c + a
				if blocks.has(n) and not seen.has(n):
					seen[n] = true
					stack.append(n)
		out.append(piece)
	return out


## Every block's cost added up (what building it takes, and what grinding it gives back).
func cost() -> Dictionary:
	var total := {}
	for c: Vector3i in blocks:
		total = Inventory.merge(total, block_cost(blocks[c].kind))
	return total


## v14 M1: whether `peer`, last seen at `near`, can reach a ship at `ship_at` flown by `pilot`. Its own pilot
## always can: the host flies the ship from the pilot's moves, so its copy runs ahead of where the pilot
## reports being, and under lag a guest welding from the cockpit was refused "out of reach".
static func in_reach(ship_at: Vector3, pilot: int, near: Vector3, peer: int) -> bool:
	return pilot == peer or ship_at.distance_to(near) <= OP_REACH
