## Bosses: where each one's lair lies, what summons it, and what it guards. Each boss's drop is needed for
## the next tier of gear, so the grind runs through them. Pure.
class_name Bosses
extends RefCounted

const DEFS := {
	"queen": {
		"name": "Rift Queen",
		"region": TerrainGen.Region.CANYONS,
		## Offered at the altar to summon her.
		"offering": {"trophy_crawler": 3},
		## Searched outward from here (metres) for the first ground in her region.
		"min_distance": 380.0,
		"body": "outhold",
	},
	"ember_titan": {
		"name": "Ember Titan",
		"region": TerrainGen.Region.CANYONS,
		"offering": {"trophy_ember": 3, "uranium_ore": 2},
		"min_distance": 300.0,
		"body": "cinder",
	},
	"rime_wyrm": {
		"name": "Rime Wyrm",
		"region": TerrainGen.Region.ICE,
		"offering": {"trophy_ice": 3, "deuterium": 4},
		"min_distance": 300.0,
		"body": "rime",
	},
}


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
			if gen.region(x, z) == d.region and gen.region_inside(x, z) > 0.8:
				return Vector2(x, z)
		r += 40.0
	return null
