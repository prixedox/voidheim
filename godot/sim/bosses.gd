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
