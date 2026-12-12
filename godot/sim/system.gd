## The solar system: the bodies you can travel between, what each is like, and what a trip costs.
## Each body has its own seed (its land), gravity, palette and resources; only the one you're on is
## simulated in full, the others advance as rates when you come back. Pure.
class_name SolarSystem
extends RefCounted

## id -> {name, seed offset, orbit (AU-ish, for trip costs), gravity (m/s² for ships; walking scales by
## it), heat (how warm it starts, for terraforming), tint [basalt, craters, ice, dunes, canyons] scale,
## unique resources, life (how thick native growth stands, 0 on dead worlds), planet (its terraforming
## values when first landed on, for a world born alive), night {drop: how far the sun's path sits lower, so nights run longer; glow: how much
## of the usual starlight and ambient light the night keeps} on worlds of long dark nights}
const BODIES := {
	"outhold": {"name": "Outhold", "seed": 0, "orbit": 1.0, "gravity": 3.6, "palette": Color(1.0, 1.0, 1.0), "landable": true,
		"blurb": "The moon you crashed on. Basalt, iron, ice."},
	"cinder": {"name": "Cinder", "seed": 7101, "orbit": 0.55, "gravity": 6.2, "palette": Color(1.25, 0.8, 0.6), "landable": true, "ground": "lava",
		"blurb": "Hot inner world. Sulphur, copper and uranium; heat-loving things that bite."},
	"rime": {"name": "Rime", "seed": 9203, "orbit": 1.8, "gravity": 2.4, "palette": Color(0.8, 0.95, 1.2), "landable": true, "ground": "frost",
		"night": {"drop": 0.45, "glow": 0.1},
		"blurb": "Frozen outer moon. Ice, aluminium, deuterium; the cold is the enemy."},
	"verdance": {"name": "Verdance", "seed": 4417, "orbit": 0.8, "gravity": 4.4, "palette": Color(0.75, 0.95, 0.8), "landable": true, "ground": "spore",
		"life": 1.0, "planet": {"heat": 20000.0, "pressure": 30000.0, "oxygen": 5000.0, "biomass": 470000.0},
		"blurb": "A warm, wet moon choked with fungus. Titanium, resin, biofibre; spores clog the suit's filter."},
	"shard_belt": {"name": "Shard Belt", "seed": 5309, "orbit": 1.5, "gravity": 0.9, "palette": Color(0.8, 0.82, 0.92), "landable": true, "ground": "shard",
		"void": true, "blurb": "A shattered moon's spires adrift over the dark. Nickel, iridium, helium-3; light gravity, and nothing below the rock."},
	"ring_station": {"name": "Ring Station", "seed": 0, "orbit": 1.25, "gravity": 0.0, "palette": Color(1, 1, 1), "landable": false,
		"blurb": "A trading ring around the gas giant. Dock to buy and sell."},
}

## The night rule of `body`: {drop, glow}; a plain day and night where it has none. A world that thaws
## (Rime) has its long nights shorten as its Heat climbs toward Cold.ENDS_AT_HEAT.
static func night(body: String, heat: float = 0.0) -> Dictionary:
	var rule: Dictionary = (BODIES[body].get("night", {"drop": 0.0, "glow": 1.0}) as Dictionary).duplicate()
	if Cold.BODY.has(body) and Cold.BODY[body].thaws:
		rule.drop = float(rule.drop) * (1.0 - smoothstep(0.0, Cold.ENDS_AT_HEAT, heat))
	return rule


## Whether `body` has long dark nights, where lights decide where you can go.
static func long_night(body: String) -> bool:
	return BODIES[body].has("night")


## A ship must climb this high above the ground to leave a body (metres).
const ESCAPE_ALTITUDE := 400.0
## Hydrogen per AU of orbit difference, plus a fixed cost to break free of gravity per m/s².
const H2_PER_AU := 600.0
const H2_PER_GRAVITY := 80.0
## Seconds of game time a trip takes per AU (the cruise, fast-forwarded).
const SECONDS_PER_AU := 1800.0


## Hydrogen a trip from one body to another burns.
## What's worth the trip on a body, for the system map: its suit danger (Cold.warning), its boss (and the
## terraforming stage of Outhold that wakes it) and its regions' signature places. "" for the station.
static func highlights(body: String) -> String:
	if not BODIES[body].landable:
		return ""
	var parts: PackedStringArray = []
	var suit := Cold.warning(body)
	if suit != "":
		parts.append(suit)
	for b: String in Bosses.DEFS:
		if Bosses.DEFS[b].body == body:
			var stage: String = Bosses.DEFS[b].wakes
			for st: Array in Terraform.STAGES:
				if st[0] == stage:
					stage = st[1]
			parts.append("Boss: the %s, woken by Outhold's %s stage." % [Bosses.DEFS[b].name, stage])
	if not is_void(body):
		var places: PackedStringArray = []
		for kind: String in RegionFeatures.KINDS:
			places.append(RegionFeatures.KINDS[kind].name)
		parts.append("Places: %s." % ", ".join(places))
	return " ".join(parts)


static func trip_fuel(from: String, to: String) -> float:
	var a: Dictionary = BODIES[from]
	var b: Dictionary = BODIES[to]
	return absf(float(a.orbit) - float(b.orbit)) * H2_PER_AU + float(a.gravity) * H2_PER_GRAVITY


static func trip_seconds(from: String, to: String) -> float:
	return absf(float(BODIES[from].orbit) - float(BODIES[to].orbit)) * SECONDS_PER_AU


## The terrain seed for a body in a world started from `world_seed`.
static func body_seed(world_seed: int, body: String) -> int:
	return world_seed + int(BODIES[body].seed)


## How much a body's walking gravity is of the moon's (the player was tuned on Outhold).
static func gravity_scale(body: String) -> float:
	return float(BODIES[body].gravity) / float(BODIES.outhold.gravity)


## Whether `body` is a field of shards over the void rather than solid ground (see TerrainGen._shard).
static func is_void(body: String) -> bool:
	return BODIES[body].get("void", false)


## How thick a body's native growth stands (0 … 1): its own forests, terraformed or not.
static func native_life(body: String) -> float:
	return float(BODIES[body].get("life", 0.0))


## The terraforming values a body has when first landed on.
static func first_planet(body: String) -> Dictionary:
	return (BODIES[body].get("planet", {}) as Dictionary).duplicate()
