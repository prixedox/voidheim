## v13 Z3, small surprises: every trip out of the air might turn up something. As you step out, a find is
## rolled, its chance low and growing with each trip that turned up nothing (a variable reward with a floor);
## a find glows somewhere ahead of where you set off, the one bright thing in the grey, and E there takes it.
## Yours, not the world's: it is gone when you are back in air. Pure.
class_name Finds
extends RefCounted

## The chance of a find on a trip, and how much each dry trip before it adds, up to MOST.
const CHANCE := 0.2
const DRY_STEP := 0.1
const MOST := 0.6
## How far ahead of where you set off (m), and how far off your heading (radians either way).
const NEAREST := 60.0
const FARTHEST := 160.0
const SPREAD := 1.0
## You take one standing this near (m).
const REACH := 2.5
## kind -> [weight, name, {item: [least, most]}, glow colour]
const KINDS := {
	"crystal_vein": [0.45, "Crystal vein", {"frost_crystal": [2, 4], "silica": [1, 3]}, Color(0.15, 0.7, 1.0)],
	"holder_trinket": [0.25, "Holder trinket", {"holder_relic": [1, 1], "credits": [20, 60]}, Color(1.0, 0.38, 0.08)],
	"glow_patch": [0.3, "Glow tuber patch", {"glow_tuber": [2, 4]}, Color(0.55, 1.0, 0.1)],
}


## The chance of a find after `dry` trips in a row with none.
static func chance(dry: int) -> float:
	return minf(MOST, CHANCE + DRY_STEP * maxi(dry, 0))


## The find of trip number `trip` in world `seed` after `dry` dry trips: {} for none, else {kind, angle (off
## your heading), dist (m)}.
static func roll(seed: int, trip: int, dry: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, trip, "finds"])
	if rng.randf() >= chance(dry):
		return {}
	var pick := rng.randf()
	var kind: String = KINDS.keys()[0]
	for k: String in KINDS:
		pick -= float(KINDS[k][0])
		kind = k
		if pick < 0.0:
			break
	return {"kind": kind, "angle": rng.randf_range(-SPREAD, SPREAD), "dist": rng.randf_range(NEAREST, FARTHEST)}


## Where a rolled find lies (x, z): `dist` ahead of `from` along `heading` turned by `angle`.
static func place(from: Vector2, heading: Vector2, found: Dictionary) -> Vector2:
	var dir := (heading if heading.length_squared() > 0.0001 else Vector2(0, -1)).normalized().rotated(float(found.angle))
	return from + dir * float(found.dist)


## What a find of `kind` holds, rolled from `seed`: {item: count}, nothing at 0.
static func loot(kind: String, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, kind, "find loot"])
	var out := {}
	var table: Dictionary = KINDS[kind][2]
	for item: String in table:
		var n := rng.randi_range(int(table[item][0]), int(table[item][1]))
		if n > 0:
			out[item] = n
	return out
