## Creatures: stats, where they live, what they drop. Each region has its own, and harder regions hold
## harder ones: the combat side of the grind. Pure.
class_name Creatures
extends RefCounted

## kind -> {name, hp, damage, speed (m/s), reach (m), windup (s), cooldown (s), sight (m), stagger
## (damage that staggers), regions, night_only, drops {item: [min, max]}, size, armor (optional: plates
## that blunt every blow, see Combat.blow; light swings barely get through, heavy ones do)}
const DEFS := {
	"crawler": {
		"name": "Dust Crawler", "hp": 40.0, "damage": 10.0, "speed": 4.2, "reach": 1.7, "windup": 0.55,
		"cooldown": 1.6, "sight": 16.0, "stagger": 20.0, "size": 1.0, "night_only": false,
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.CRATERS, TerrainGen.Region.DUNES],
		"drops": {"hide": [1, 2], "crawler_meat": [1, 2], "chitin": [0, 1], "trophy_crawler": [0, 1]},
	},
	"stalker": {
		"armor": 8.0, "name": "Rift Stalker", "hp": 130.0, "damage": 24.0, "speed": 5.5, "reach": 2.3, "windup": 0.7,
		"cooldown": 2.0, "sight": 24.0, "stagger": 45.0, "size": 1.6, "night_only": false,
		"regions": [TerrainGen.Region.CANYONS, TerrainGen.Region.ICE],
		"drops": {"chitin": [2, 4], "hide": [1, 2]},
	},
	"night_crawler": {
		"name": "Gloom Crawler", "hp": 70.0, "damage": 16.0, "speed": 5.0, "reach": 1.8, "windup": 0.5,
		"cooldown": 1.4, "sight": 22.0, "stagger": 30.0, "size": 0.95, "night_only": true,
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.CRATERS, TerrainGen.Region.DUNES, TerrainGen.Region.CANYONS, TerrainGen.Region.ICE],
		"drops": {"chitin": [1, 3], "crawler_meat": [1, 2]},
	},
	"ember_crawler": {
		"name": "Ember Crawler", "hp": 70.0, "damage": 16.0, "speed": 4.6, "reach": 1.8, "windup": 0.5,
		"cooldown": 1.5, "sight": 18.0, "stagger": 30.0, "size": 0.9, "night_only": false, "body": "cinder",
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.CRATERS, TerrainGen.Region.DUNES, TerrainGen.Region.ICE],
		"drops": {"chitin": [1, 2], "sulphur": [1, 2], "trophy_ember": [0, 1]},
	},
	"magma_stalker": {
		"armor": 12.0, "name": "Magma Stalker", "hp": 220.0, "damage": 34.0, "speed": 5.2, "reach": 2.5, "windup": 0.75,
		"cooldown": 2.0, "sight": 26.0, "stagger": 70.0, "size": 1.5, "night_only": false, "body": "cinder",
		"regions": [TerrainGen.Region.CANYONS, TerrainGen.Region.CRATERS],
		"drops": {"chitin": [2, 4], "copper_ore": [1, 3]},
	},
	"ice_crawler": {
		"name": "Ice Crawler", "hp": 60.0, "damage": 14.0, "speed": 4.4, "reach": 1.8, "windup": 0.55,
		"cooldown": 1.6, "sight": 18.0, "stagger": 28.0, "size": 0.9, "night_only": false, "body": "rime",
		"regions": [TerrainGen.Region.BASALT, TerrainGen.Region.CRATERS, TerrainGen.Region.DUNES, TerrainGen.Region.ICE],
		"drops": {"hide": [1, 2], "ice": [1, 2], "trophy_ice": [0, 1]},
	},
	"frost_stalker": {
		"armor": 12.0, "name": "Frost Stalker", "hp": 200.0, "damage": 30.0, "speed": 5.6, "reach": 2.4, "windup": 0.7,
		"cooldown": 1.9, "sight": 26.0, "stagger": 60.0, "size": 1.4, "night_only": false, "body": "rime",
		"regions": [TerrainGen.Region.ICE, TerrainGen.Region.CANYONS],
		"drops": {"hide": [2, 3], "frost_crystal": [1, 2]},
	},
	"ember_titan": {
		"name": "Ember Titan", "hp": 1600.0, "damage": 55.0, "speed": 3.4, "reach": 4.2, "windup": 1.1,
		"cooldown": 2.4, "sight": 50.0, "stagger": 350.0, "size": 3.6, "night_only": false, "boss": true, "body": "cinder",
		"regions": [],
		"drops": {"ember_heart": [1, 1], "uranium_ore": [4, 6]},
	},
	"rime_wyrm": {
		"name": "Rime Wyrm", "hp": 1400.0, "damage": 50.0, "speed": 4.2, "reach": 4.0, "windup": 1.0,
		"cooldown": 2.2, "sight": 50.0, "stagger": 320.0, "size": 3.4, "night_only": false, "boss": true, "body": "rime",
		"regions": [],
		"drops": {"wyrm_scale": [1, 2], "deuterium": [4, 6]},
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


## The kinds that may appear in a region of a body by day or by night.
## A strike lands on what stands within its reach times STRIKE_REACH, in front of it: inside a cone whose
## half-angle has this cosine. Bosses paint exactly this area on the ground through their wind-up.
const STRIKE_REACH := 1.25
const STRIKE_CONE := 0.3
## Wind-ups at least this long (seconds), bosses' longer: time to see a strike coming and get out.
const MIN_WINDUP := 0.5
const MIN_BOSS_WINDUP := 0.9


## Whether a strike reaches a target `to_target` away (flat) from a creature facing `forward`.
static func strike_lands(def: Dictionary, to_target: Vector3, forward: Vector3) -> bool:
	return to_target.length() < float(def.reach) * STRIKE_REACH and forward.dot(to_target.normalized()) > STRIKE_CONE


static func for_region(region: TerrainGen.Region, night: bool, body: String = "outhold") -> Array[String]:
	var out: Array[String] = []
	for kind: String in DEFS:
		var d: Dictionary = DEFS[kind]
		if d.get("body", "outhold") == body and (d.regions as Array).has(region) and (night or not d.night_only):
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
