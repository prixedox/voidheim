## Farming, Valheim's and Planet Crafter's: seeds found out in the world grow in a planter standing in a
## room with air, and a ripe planter gives its crop and seeds to plant again. Pure.
class_name Farm
extends RefCounted

## crop -> {seed (the item planted), grow (seconds of game time to ripen), yield {item: [min, max]}}.
## Every harvest gives back at least one seed, so a crop once found never runs out.
const CROPS := {
	"lichen": {"seed": "lichen_spores", "grow": 600.0, "yield": {"lichen": [3, 5], "lichen_spores": [1, 2]}},
	"glow_tuber": {"seed": "tuber_eye", "grow": 900.0, "yield": {"glow_tuber": [2, 4], "tuber_eye": [1, 2]}},
	"frost_bean": {"seed": "frost_bean_seed", "grow": 1200.0, "yield": {"frost_bean": [4, 6], "frost_bean_seed": [1, 2]}},
	"sun_melon": {"seed": "melon_seed", "grow": 1800.0, "yield": {"sun_melon": [1, 2], "melon_seed": [1, 3]}},
}


## The crop a seed grows, or "" if `item` is no seed.
static func crop_of(item: String) -> String:
	for c: String in CROPS:
		if CROPS[c].seed == item:
			return c
	return ""


## 0 … 1: how far a crop planted at `since` has grown by `now`.
static func growth(crop: String, since: float, now: float) -> float:
	return clampf((now - since) / float(CROPS[crop].grow), 0.0, 1.0)


static func ripe(crop: String, since: float, now: float) -> bool:
	return growth(crop, since, now) >= 1.0


## What a harvest gives, the same for the same planter and planting (so every player's copy agrees).
static func harvest(crop: String, key: String, since: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, since, "harvest"])
	var out := {}
	var y: Dictionary = CROPS[crop].yield
	for id: String in y:
		out[id] = rng.randi_range(int(y[id][0]), int(y[id][1]))
	return out
