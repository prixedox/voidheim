## Terraforming: four planet-wide values that machines raise every second, their sum the Terraformation
## Index (TI), and the stages the planet passes through as it climbs. What the world looks like at a TI —
## sky, haze, clouds, ice, water — is a pure function of the values, so it can be tested and saved as four
## numbers. Pure.
class_name Terraform
extends RefCounted

## Units, roughly Planet Crafter's spirit: heat in kelvin gained, pressure in millipascals, oxygen in
## parts per million, biomass in kilograms. The TI weighs them so each matters about equally.
const WEIGHTS := {"heat": 1.0, "pressure": 1.0, "oxygen": 1.0, "biomass": 1.0}

## [id, name, TI needed, what it opens]
const STAGES := [
	["dead", "Dead Moon", 0.0, ""],
	["haze", "Thin Haze", 200.0, "Vents can be built"],
	["blue_sky", "Blue Sky", 1500.0, "Algae generators can be built"],
	["thaw", "Ice Thaw", 6000.0, "The ice begins to melt"],
	["rain", "First Rain", 18000.0, "Rain falls; pools gather"],
	["lakes", "Lakes", 45000.0, "Water rises in the basins"],
	["moss", "Moss", 100000.0, "Lichen and moss take hold"],
	["grass", "Grass", 220000.0, "Grass spreads from what you plant"],
	["trees", "Trees", 500000.0, "Trees grow"],
	["breathable", "Breathable Air", 1200000.0, "You can breathe outside; Mk III machines and biodomes can be built"],
	# After the air: life arrives, each stage opening the machine that brings the next.
	["flowers", "Flowers", 3000000.0, "Flowers bloom; insect hives can be built"],
	["insects", "Insects", 6000000.0, "Insects hum over the meadows; fish farms can be built in the lakes"],
	["fish", "Fish", 10000000.0, "Fish swim in the lakes; animal feeders can be built"],
	["animals", "Animals", 15000000.0, "Herds graze the plains"],
	["living", "Living World", 28000000.0, "Outhold is alive"],
]

## Machine kind -> what it adds per second.
const MACHINES := {
	# v11 A2: every machine before the air at a third of its first guess (the pacing model had the air
	# breathable before the first trip, against the goal ladder; see docs/pacing.md).
	"heater": {"heat": 0.2},
	"vent": {"pressure": 0.3},
	"algae_generator": {"oxygen": 0.27, "biomass": 0.07},
	"vegetube": {"biomass": 0.5, "oxygen": 0.13},
	"tree_spreader": {"biomass": 1.7, "oxygen": 1.0},
	# Later tiers: ten times the first, then a fusion heater for the long climb to breathable air.
	"heater_2": {"heat": 2.0},
	"vent_2": {"pressure": 2.7},
	"fusion_heater": {"heat": 15.0, "pressure": 3.3},
	# Tier 3, after the air: the big heater and vent, and the machines that bring life.
	"heater_3": {"heat": 150.0},
	"vent_3": {"pressure": 120.0},
	"biodome": {"biomass": 90.0, "oxygen": 60.0},
	"insect_hive": {"biomass": 160.0, "oxygen": 80.0},
	"fish_farm": {"biomass": 260.0, "oxygen": 120.0},
	"animal_feeder": {"biomass": 420.0, "heat": 40.0},
	# Cinder's cooler: shade, a value of its own that crusts the lava over and takes the bite out of the sun.
	"sunshade": {"shade": 1.0},
}
## Values a planet keeps besides the four the TI weighs.
const EXTRA: Array[String] = ["shade"]
## Shade at which Cinder's lava has crusted over and its sun no longer cooks a suit.
const SHADE_ENDS := 6000.0


static func ti(values: Dictionary) -> float:
	var total := 0.0
	for k: String in WEIGHTS:
		total += float(values.get(k, 0.0)) * float(WEIGHTS[k])
	return total


## The index of the highest stage reached.
static func stage_index(values: Dictionary) -> int:
	var t := ti(values)
	var at := 0
	for i in STAGES.size():
		if t >= float(STAGES[i][2]):
			at = i
	return at


static func stage_id(values: Dictionary) -> String:
	return STAGES[stage_index(values)][0]


## Whether a stage (by id) has been reached.
static func reached(values: Dictionary, stage: String) -> bool:
	for i in stage_index(values) + 1:
		if STAGES[i][0] == stage:
			return true
	return false


## The values after `dt` seconds of the given machines running ({kind: count}) at a power share (0 … 1).
static func step(values: Dictionary, machines: Dictionary, dt: float, power: float = 1.0) -> Dictionary:
	var out := values.duplicate()
	for k: String in WEIGHTS:
		out[k] = float(out.get(k, 0.0))
	for kind: String in machines:
		var adds: Dictionary = MACHINES[kind]
		for k: String in adds:
			out[k] = float(out.get(k, 0.0)) + float(adds[k]) * int(machines[kind]) * dt * power
	return out


## Whether machines stand built ({kind: count}) but run short of power at `power` (0 … 1): they slow, and
## at 0 stand idle, so the game says why the planet's values aren't rising (Hints "machine_power").
static func short_of_power(machines: Dictionary, power: float) -> bool:
	return not machines.is_empty() and power < 1.0


## 0 … 1: how far Cinder's lava has crusted over under its sunshades.
static func crust(values: Dictionary) -> float:
	return smoothstep(0.0, SHADE_ENDS, float(values.get("shade", 0.0)))


## 0 … 1: how far the planet is from dead to breathable, eased so early stages show quickly.
static func progress(values: Dictionary) -> float:
	var top := 1200000.0
	return clampf(log(1.0 + ti(values)) / log(1.0 + top), 0.0, 1.0)


## 0 … 1: how wet the ground looks, darker and glossier, from nothing before First Rain to soaked in a
## Living World (eased on the TI's log, like progress). First guesses.
static func wetness(values: Dictionary) -> float:
	var from := log(1.0 + _stage_ti("rain"))
	var to := log(1.0 + _stage_ti("living"))
	return clampf((log(1.0 + ti(values)) - from) / (to - from), 0.0, 1.0)


## How loud a living world's night is, 0 … 1 per bed, at `night` (0 day … 1 night): insects chirp from
## the Insects stage, frog-like callers join from Fish, each swelling in as its stage takes hold. Frogs call
## only by the water: `shore` is how near it is (1 at the edge … 0 out of earshot, see `shore`).
static func night_chorus(values: Dictionary, night: float, shore := 1.0) -> Dictionary:
	var t := ti(values)
	var swell := func(stage: String, full: float) -> float:
		return lerpf(0.4, 1.0, smoothstep(0.0, full, t - _stage_ti(stage))) if reached(values, stage) else 0.0
	return {
		"crickets": night * float(swell.call("insects", 2000000.0)),
		"frogs": night * shore * float(swell.call("fish", 3000000.0)),
	}


## How near water is to (x, z), 1 standing in or by it … 0 at `reach` m or more: `height` (x, z) -> ground
## is sampled on rings every SHORE_STEP m, and ground below `level` is water.
const SHORE_STEP := 10.0

static func shore(height: Callable, x: float, z: float, level: float, reach := 60.0) -> float:
	if float(height.call(x, z)) < level:
		return 1.0
	var r := SHORE_STEP
	while r <= reach:
		for i in 12:
			var a := TAU * i / 12.0
			if float(height.call(x + cos(a) * r, z + sin(a) * r)) < level:
				return clampf(1.0 - (r - SHORE_STEP) / reach, 0.0, 1.0)
		r += SHORE_STEP
	return 0.0


static func _stage_ti(stage: String) -> float:
	for s: Array in STAGES:
		if s[0] == stage:
			return float(s[2])
	return INF


## What the sky and land look like: {sky_top, sky_horizon, fog_density, cloud_cover, ice, water_level}.
## Pressure thickens the haze then turns the sky blue; heat melts ice; oxygen and pressure bring clouds
## and water.
static func atmosphere(values: Dictionary) -> Dictionary:
	var t := ti(values)
	var air := smoothstep(0.0, 1500.0, float(values.get("pressure", 0.0)) * 2.0 + t * 0.2)
	var blue := smoothstep(800.0, 6000.0, t)
	var wet := smoothstep(12000.0, 60000.0, t)
	var dead_top := Color(0.10, 0.11, 0.16)
	var dead_horizon := Color(0.74, 0.62, 0.52)
	var blue_top := Color(0.22, 0.42, 0.78)
	var blue_horizon := Color(0.72, 0.82, 0.92)
	return {
		"sky_top": dead_top.lerp(blue_top, blue),
		"sky_horizon": dead_horizon.lerp(blue_horizon, blue),
		"fog_density": 0.0016 + 0.0024 * air * (1.0 - blue * 0.6),
		"cloud_cover": 0.75 * wet,
		"ice": 1.0 - smoothstep(4000.0, 30000.0, float(values.get("heat", 0.0)) * 4.0),
		"water_level": lerpf(-60.0, -6.0, wet),
	}
