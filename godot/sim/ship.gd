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
	"wheel": {"name": "Rover Wheel", "mass": 350.0, "cost": {"plate": 3, "iron_ingot": 2, "hide": 2}, "power": -2.0, "wheel": true},
}

## The ship build menu: every block, in the order its pages show them, nine to a page.
const MENU: Array[String] = ["armor", "cockpit", "ion_thruster", "atmo_thruster", "hydrogen_thruster", "gyro", "battery", "reactor", "cargo", "hydrogen_tank", "landing_gear", "wheel", "connector", "heavy_armor", "armor_slope", "window", "light", "ship_solar", "antenna", "medical_bay"]

## A wheel: its suspension reach below the block's centre, spring stiffness per tonne carried, drive
## force and steering torque per wheel.
const WHEEL_REACH := 2.8
## A landing gear locks when it's this close above something (metres from its block's centre), and the
## ship has nearly stopped (m/s).
const GEAR_REACH := 2.0
const GEAR_LOCK_SPEED := 1.0
## Two connectors dock when their centres are this close (metres): blocks side by side, give or take.
const DOCK_REACH := 3.2
const WHEEL_DRIVE := 6000.0
const WHEEL_STEER := 9000.0

## Cell -> {kind, dir}; dir (0 … 5, an index into AXES) is which way a thruster's nozzle points.
var blocks := {}


func add(cell: Vector3i, kind: String, dir: int = 0) -> void:
	assert(BLOCKS.has(kind), "unknown block %s" % kind)
	blocks[cell] = {"kind": kind, "dir": dir}


func mass() -> float:
	var m := 0.0
	for c: Vector3i in blocks:
		m += float(BLOCKS[blocks[c].kind].mass)
	return m


## Centre of mass, in metres in the ship's own frame.
func centre_of_mass() -> Vector3:
	var sum := Vector3.ZERO
	var m := 0.0
	for c: Vector3i in blocks:
		var bm: float = BLOCKS[blocks[c].kind].mass
		sum += Vector3(c) * BLOCK * bm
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
	return c


## Hydrogen burned per second with every hydrogen thruster at full thrust.
func h2_burn() -> float:
	var b := 0.0
	for cell: Vector3i in blocks:
		b += float(BLOCKS[blocks[cell].kind].get("fuel", 0.0))
	return b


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
			out[push] += float(def.thrust) * efficiency(b.kind, air)
	return out


## Whether it can lift itself off the ground under `gravity` (m/s², ship-up being +y).
func can_lift(gravity: float, air: float) -> bool:
	return thrust(air)[2] > mass() * gravity


func torque() -> float:
	var t := 0.0
	for c: Vector3i in blocks:
		t += float(BLOCKS[blocks[c].kind].get("torque", 0.0))
	return t


## Net power at rest (kW): reactors make it, everything powered uses it (thrusters only when firing).
func power_balance(firing: bool) -> float:
	var p := 0.0
	for c: Vector3i in blocks:
		var def: Dictionary = BLOCKS[blocks[c].kind]
		if def.has("thrust") and not firing:
			continue
		p += float(def.get("power", 0.0))
	return p


## kW the ship's solar panels make at `daylight` (0 … 1).
func solar(daylight: float) -> float:
	var kw := 0.0
	for c: Vector3i in blocks:
		kw += float(BLOCKS[blocks[c].kind].get("solar", 0.0)) * daylight
	return kw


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
	return (widest + 0.5) * BLOCK + 0.8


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
		total = Inventory.merge(total, BLOCKS[blocks[c].kind].cost)
	return total
