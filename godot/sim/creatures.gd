## Creatures: stats, where they live, what they drop. Each region has its own, and harder regions hold
## harder ones: the combat side of the grind. Pure.
class_name Creatures
extends RefCounted

## kind -> {name, hp, damage, speed (m/s), reach (m), windup (s), cooldown (s), sight (m), stagger
## (damage that staggers), regions, night_only, drops {item: [min, max]}, size}
const DEFS := {
	"crawler": {
		"name": "Dust Crawler", "hp": 40.0, "damage": 10.0, "speed": 4.2, "reach": 1.7, "windup": 0.55,
		"cooldown": 1.6, "sight": 16.0, "stagger": 20.0, "size": 0.8, "night_only": false,
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.CRATERS, TerrainGen.Region.DUNES],
		"drops": {"hide": [1, 2], "crawler_meat": [1, 2], "chitin": [0, 1], "trophy_crawler": [0, 1]},
	},
	"stalker": {
		"name": "Rift Stalker", "hp": 130.0, "damage": 24.0, "speed": 5.5, "reach": 2.3, "windup": 0.7,
		"cooldown": 2.0, "sight": 24.0, "stagger": 45.0, "size": 1.3, "night_only": false,
		"regions": [TerrainGen.Region.CANYONS, TerrainGen.Region.ICE],
		"drops": {"chitin": [2, 4], "hide": [1, 2]},
	},
	"night_crawler": {
		"name": "Gloom Crawler", "hp": 70.0, "damage": 16.0, "speed": 5.0, "reach": 1.8, "windup": 0.5,
		"cooldown": 1.4, "sight": 22.0, "stagger": 30.0, "size": 0.95, "night_only": true,
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.CRATERS, TerrainGen.Region.DUNES, TerrainGen.Region.CANYONS, TerrainGen.Region.ICE],
		"drops": {"chitin": [1, 3], "crawler_meat": [1, 2]},
	},
	"grazer": {
		"name": "Meadow Grazer", "hp": 60.0, "damage": 0.0, "speed": 5.5, "reach": 0.0, "windup": 1.0,
		"cooldown": 1.0, "sight": 12.0, "stagger": 25.0, "size": 1.4, "night_only": false, "passive": true,
		"regions": [],
		"drops": {"hide": [2, 3], "crawler_meat": [2, 3]},
	},
	"queen": {
		"name": "Rift Queen", "hp": 900.0, "damage": 38.0, "speed": 3.8, "reach": 3.6, "windup": 1.0,
		"cooldown": 2.2, "sight": 45.0, "stagger": 220.0, "size": 3.0, "night_only": false, "boss": true,
		"regions": [],
		"drops": {"queen_gland": [1, 1], "chitin": [6, 10]},
	},
}


## The kinds that may appear in a region by day or by night.
static func for_region(region: TerrainGen.Region, night: bool) -> Array[String]:
	var out: Array[String] = []
	for kind: String in DEFS:
		var d: Dictionary = DEFS[kind]
		if (d.regions as Array).has(region) and (night or not d.night_only):
			out.append(kind)
	return out


static func roll_drops(kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	var table: Dictionary = DEFS[kind].drops
	for item: String in table:
		var n := rng.randi_range(int(table[item][0]), int(table[item][1]))
		if n > 0:
			out[item] = n
	return out
