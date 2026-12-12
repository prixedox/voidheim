## Bosses: where each one's lair lies, when it wakes, and what it guards. Warming the home moon (Outhold)
## stirs them: each wakes at a stage of its terraforming, which the game announces and marks with a
## beam over the lair. The player still chooses when to go down and wake it fully, so a fight is never
## forced on anyone unready. Each boss's drop is needed for the next tier of gear. Pure.
class_name Bosses
extends RefCounted

const DEFS := {
	"queen": {
		"name": "Rift Queen",
		"region": TerrainGen.Region.CANYONS,
		## Outhold's terraforming stage that wakes her.
		"wakes": "haze",
		## Searched outward from here (metres) for the first ground in her region.
		"min_distance": 380.0,
		"body": "outhold",
	},
	"ember_titan": {
		"name": "Ember Titan",
		"region": TerrainGen.Region.CANYONS,
		"wakes": "blue_sky",
		"min_distance": 300.0,
		"body": "cinder",
	},
	"rime_wyrm": {
		"name": "Rime Wyrm",
		"region": TerrainGen.Region.ICE,
		"wakes": "thaw",
		"min_distance": 300.0,
		"body": "rime",
	},
	"hulk_core": {
		"name": "Hulk Core",
		"region": TerrainGen.Region.CANYONS,
		"wakes": "trees",
		"min_distance": 340.0,
		"body": "shard_belt",
	},
	"bloom_mother": {
		"name": "Bloom Mother",
		"region": TerrainGen.Region.DUNES,
		"wakes": "grass",
		"min_distance": 320.0,
		"body": "verdance",
	},
}


## Whether `boss` is awake, with the home moon's terraforming at `home`.
static func awake(boss: String, home: Dictionary) -> bool:
	return Terraform.reached(home, DEFS[boss].wakes)


## The lair's position: the first point of the boss's region found on rings outward from min_distance,
## walking each ring at a seeded angle. Deterministic per seed; null if the moon has none of that region.
static func lair(gen: TerrainGen, boss: String) -> Variant:
	var d: Dictionary = DEFS[boss]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.world_seed, boss])
	var start := rng.randf() * TAU
	var r: float = d.min_distance
	while r < TerrainGen.RADIUS - 60.0:
		var steps := int(r * TAU / 30.0)
		for i in steps:
			var a := start + TAU * i / steps
			var x := cos(a) * r
			var z := sin(a) * r
			if gen.region(x, z) == d.region and gen.region_inside(x, z) > 0.8 and not gen.void_at(x, z):
				return Vector2(x, z)
		r += 40.0
	return null


# --- v12: boss fights in phases -------------------------------------------------------------------------
# A boss fight is a stand at its lair. As the boss's health falls past each phase's `below` (a share of its
# health) it turns: faster, quicker to strike, and throwing its own specials between its blows, each one
# painted on the ground first so it can be read and dodged. The game's side is game/creatures/boss_brain.gd.

## Specials: what each does, how long its warning shows (s), and its numbers. Damage is before `power`.
## slam: a ring painted where you stand, then a blow to all inside. quake: a wide ring round the boss itself.
## charge: a lane painted ahead of it, then it rushes down it, striking all in its path. volley: bolts thrown
## in a fan. summon: its small fry called up from the ground around it.
const SPECIALS := {
	"slam": {"telegraph": 1.4, "radius": 5.0, "damage": 45.0},
	"quake": {"telegraph": 1.8, "radius": 11.0, "damage": 35.0},
	"charge": {"telegraph": 1.1, "length": 24.0, "width": 3.2, "damage": 55.0, "speed": 26.0},
	"volley": {"telegraph": 0.8, "count": 5, "spread": 0.9, "damage": 22.0, "speed": 18.0, "range": 40.0},
	"summon": {"telegraph": 1.0, "count": 2},
}

## Per boss: `power` scales its specials' damage; `color` paints its warnings, bolts and arena; `rite` is
## said as it is called up; `phases` in order, each {below (share of health it starts under), speed and
## windup (times its own), every (s between specials), specials [names], line (said as it turns)}.
const FIGHTS := {
	"queen": {
		"power": 1.0, "color": Color(1.0, 0.45, 0.2), "rite": "The obelisk drinks the light. Something heaves under the canyon floor...",
		"phases": [
			{"below": 1.0, "speed": 1.0, "windup": 1.0, "every": 10.0, "specials": ["summon", "slam"], "line": ""},
			{"below": 0.6, "speed": 1.15, "windup": 0.9, "every": 7.5, "specials": ["slam", "charge", "summon"], "line": "The Rift Queen shrieks: the brood answers!"},
			{"below": 0.3, "speed": 1.3, "windup": 0.8, "every": 5.5, "specials": ["charge", "quake", "summon"], "line": "The Rift Queen thrashes, maddened!"},
		],
	},
	"ember_titan": {
		"power": 1.3, "color": Color(1.0, 0.35, 0.05), "rite": "The basalt cracks and glows. The ground beneath the lair begins to boil...",
		"phases": [
			{"below": 1.0, "speed": 1.0, "windup": 1.0, "every": 9.0, "specials": ["slam", "volley"], "line": ""},
			{"below": 0.65, "speed": 1.1, "windup": 0.9, "every": 7.0, "specials": ["quake", "volley", "slam", "summon"], "line": "The Ember Titan's plates split: magma pours through!"},
			{"below": 0.3, "speed": 1.25, "windup": 0.8, "every": 5.0, "specials": ["quake", "volley", "charge"], "line": "The Ember Titan erupts!"},
		],
	},
	"rime_wyrm": {
		"power": 1.6, "color": Color(0.5, 0.85, 1.0), "rite": "Frost crawls up the obelisk. Far below, the ice groans and splits...",
		"phases": [
			{"below": 1.0, "speed": 1.0, "windup": 1.0, "every": 9.0, "specials": ["charge", "volley"], "line": ""},
			{"below": 0.5, "speed": 1.25, "windup": 0.85, "every": 6.0, "specials": ["charge", "quake", "volley", "summon"], "line": "The Rime Wyrm coils and the air freezes!"},
		],
	},
	"bloom_mother": {
		"power": 1.9, "color": Color(0.6, 1.0, 0.35), "rite": "Spores rise from the stones. The dunes shiver as roots stir underneath...",
		"phases": [
			{"below": 1.0, "speed": 1.0, "windup": 1.0, "every": 8.0, "specials": ["summon", "volley"], "line": ""},
			{"below": 0.6, "speed": 1.1, "windup": 0.9, "every": 6.5, "specials": ["volley", "slam", "summon"], "line": "The Bloom Mother bursts into flower: her spores thicken!"},
			{"below": 0.25, "speed": 1.2, "windup": 0.8, "every": 4.5, "specials": ["quake", "volley", "summon"], "line": "The Bloom Mother withers and rages!"},
		],
	},
	"hulk_core": {
		"power": 2.2, "color": Color(0.75, 0.55, 1.0), "rite": "The shard hums. Old Holder machinery wakes deep inside the rock...",
		"phases": [
			{"below": 1.0, "speed": 1.0, "windup": 1.0, "every": 8.0, "specials": ["volley", "slam"], "line": ""},
			{"below": 0.66, "speed": 1.1, "windup": 0.9, "every": 6.5, "specials": ["volley", "charge", "summon"], "line": "The Hulk Core's shell opens: its sentries wake!"},
			{"below": 0.33, "speed": 1.2, "windup": 0.8, "every": 4.5, "specials": ["quake", "volley", "charge", "summon"], "line": "The Hulk Core overloads!"},
		],
	},
}

## The arena: a ring this wide (m) round the lair. A boss strays no further; with no one inside it for
## RESET_AFTER seconds it goes back to its lair and heals REGEN of its health a second.
const ARENA := 48.0
const RESET_AFTER := 10.0
const REGEN := 0.04
## How long the rite at the obelisk takes before the boss breaks out of the ground (s).
const RITE := 4.0


## The phase (0-based) a boss with `frac` of its health left is in: the last whose `below` it is under.
static func phase(boss: String, frac: float) -> int:
	var list: Array = FIGHTS[boss].phases
	var p := 0
	for i in range(1, list.size()):
		if frac <= float(list[i].below):
			p = i
	return p


## How many phases boss's fight has.
static func phase_count(boss: String) -> int:
	return (FIGHTS[boss].phases as Array).size()


## The special a boss in phase `ph` throws for a roll in [0, 1).
static func special(boss: String, ph: int, roll: float) -> String:
	var list: Array = FIGHTS[boss].phases[ph].specials
	return list[clampi(int(roll * list.size()), 0, list.size() - 1)]


## Special `name` as boss throws it: SPECIALS' numbers with its damage scaled by the boss's power.
static func attack(boss: String, name: String) -> Dictionary:
	var a: Dictionary = (SPECIALS[name] as Dictionary).duplicate()
	if a.has("damage"):
		a.damage = float(a.damage) * float(FIGHTS[boss].power)
	return a


## Boss creature def `def` as it fights in phase `ph`: faster and quicker to strike, but its wind-up never
## under the floor every boss keeps (Creatures.MIN_BOSS_WINDUP; v14 PT14: the last phases wound up in 0.8 s).
static func phase_def(boss: String, def: Dictionary, ph: int) -> Dictionary:
	var p: Dictionary = FIGHTS[boss].phases[ph]
	var out := def.duplicate()
	out.speed = float(def.speed) * float(p.speed)
	out.windup = maxf(float(def.windup) * float(p.windup), Creatures.MIN_BOSS_WINDUP)
	out.cooldown = float(def.cooldown) * float(p.windup)
	return out


## Whether flat point `at` is inside a ring of `radius` round `center`.
static func in_ring(center: Vector2, radius: float, at: Vector2) -> bool:
	return center.distance_to(at) <= radius


## Whether flat point `at` is in the lane `length` long and `width` wide from `from` along unit `dir`.
static func in_lane(from: Vector2, dir: Vector2, length: float, width: float, at: Vector2) -> bool:
	var rel := at - from
	var along := rel.dot(dir)
	return along >= 0.0 and along <= length and absf(rel.dot(Vector2(-dir.y, dir.x))) <= width * 0.5


## `count` unit directions fanned evenly `spread` radians wide about unit `dir`.
static func fan(dir: Vector2, count: int, spread: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in count:
		var t := 0.0 if count == 1 else float(i) / (count - 1) - 0.5
		out.append(dir.rotated(t * spread))
	return out


## Whether flat point `at` is outside the arena round `lair`.
static func outside(lair: Vector2, at: Vector2) -> bool:
	return lair.distance_to(at) > ARENA
