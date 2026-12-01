## Points of interest: signal beacons, supply caches, crashed probes, cave mouths, supply drops, Holder
## survey towers (searched, they put the land around them on your map) and abandoned outposts, about one every
## CELL metres across a world on a jittered grid the seed lays out. Each holds a fixed loot, can be searched
## once, and is often guarded. None crowd the landing site or anything given to keep clear. Pure.
class_name Points
extends RefCounted

const CELL := 150.0
const CHANCE := 0.8
## None this close to the landing site (m).
const CLEAR := 70.0
## You search one standing this near (m).
const REACH := 3.5
## kind -> [weight, chance of a guard, name]
const KINDS := {
	"beacon": [0.22, 0.5, "Signal beacon"],
	"supply_cache": [0.2, 0.5, "Supply cache"],
	"probe": [0.18, 0.6, "Crashed probe"],
	"cave_mouth": [0.1, 1.0, "Cave mouth"],
	"supply_drop": [0.12, 0.4, "Supply drop"],
	"survey_tower": [0.08, 0.3, "Survey tower"],
	"outpost": [0.1, 0.7, "Abandoned outpost"],
}
## A survey tower, searched, puts the land this far round it on your map (m).
const SURVEY_REACH := 420.0
## kind -> {item: [least, most]}
const LOOT := {
	"beacon": {"circuit": [1, 3], "wire": [2, 5], "credits": [20, 60]},
	"supply_cache": {"ration": [2, 4], "oxygen_canister": [1, 2], "suit_patch": [1, 2], "hydrogen_cell": [0, 2], "lichen_spores": [1, 3], "tuber_eye": [0, 2]},
	"probe": {"plate": [3, 6], "circuit": [1, 2], "glass": [1, 3], "aluminium_ingot": [0, 2], "frost_bean_seed": [0, 2], "melon_seed": [0, 1]},
	"cave_mouth": {"iron_ore": [4, 8], "copper_ore": [2, 5], "silica": [2, 4], "cobalt_ore": [0, 2]},
	"supply_drop": {"ration": [2, 5], "oxygen_canister": [2, 3], "hydrogen_cell": [1, 3], "suit_patch": [1, 3], "iron_bolt": [4, 10]},
	"survey_tower": {"circuit": [1, 2], "wire": [2, 4], "credits": [10, 40]},
	"outpost": {"plate": [4, 8], "steel": [1, 3], "ration": [1, 3], "oxygen_canister": [1, 2], "screw": [10, 20], "motor": [0, 1]},
}


## The points of the world `gen` makes: [{id, kind, x, z, yaw, guarded, note}], `note` the field note
## (HolderLogs.NOTES) a probe or beacon holds, or "": the body's notes go to its probes and beacons
## nearest the landing site first, so they are found in reading order. `keep_clear` are (x, z, room)
## spots nothing may stand within `room` metres of.
static func of(gen: TerrainGen, keep_clear: Array[Vector3]) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.world_seed, gen.body, "points"])
	var out: Array[Dictionary] = []
	var cells := ceili(TerrainGen.RADIUS / CELL)
	for i in range(-cells, cells):
		for j in range(-cells, cells):
			# Rolled for every square, so one being skipped never shifts the rest.
			var roll := rng.randf()
			var kind := _pick(rng.randf())
			var at := Vector2((i + rng.randf_range(0.2, 0.8)) * CELL, (j + rng.randf_range(0.2, 0.8)) * CELL)
			var yaw := rng.randf() * TAU
			var guarded := rng.randf() < float(KINDS[kind][1])
			if roll >= CHANCE or at.length() > TerrainGen.RADIUS - 60.0 or at.length() < CLEAR or gen.void_at(at.x, at.y):
				continue
			if keep_clear.any(func(p: Vector3) -> bool: return Vector2(p.x, p.y).distance_to(at) < p.z):
				continue
			out.append({"id": "%s:point:%d:%d" % [gen.body, i, j], "kind": kind, "x": at.x, "z": at.y, "yaw": yaw, "guarded": guarded, "note": ""})
	var holders := out.filter(func(p: Dictionary) -> bool: return p.kind in ["probe", "beacon"])
	holders.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vector2(a.x, a.z).length() < Vector2(b.x, b.z).length())
	var notes := HolderLogs.notes_for(gen.body)
	for k in mini(notes.size(), holders.size()):
		holders[k].note = notes[k]
	return out


## What searching the point `id` of `kind` gives, fixed per point.
static func loot(id: String, kind: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([id, "loot"])
	var out := {}
	for item: String in LOOT[kind]:
		var n := rng.randi_range(int(LOOT[kind][item][0]), int(LOOT[kind][item][1]))
		if n > 0:
			out[item] = n
	return out


## An outpost is searched from inside its shelter (its locker stands by the back wall): this far either side
## of its middle across (x) and back to front (z), in its own frame (m; the walls are 4 m by 3 m).
const OUTPOST_INSIDE := Vector2(1.85, 1.35)


## Whether someone at `at` can search point `p`: inside an outpost's shelter, else within REACH + `slack`.
static func can_search(p: Dictionary, at: Vector3, slack := 0.0) -> bool:
	if p.kind == "outpost":
		var local := Vector3(at.x - float(p.x), 0, at.z - float(p.z)).rotated(Vector3.UP, -float(p.yaw))
		return absf(local.x) < OUTPOST_INSIDE.x and absf(local.z) < OUTPOST_INSIDE.y
	return Vector2(at.x - float(p.x), at.z - float(p.z)).length() < REACH + slack


## Where point `p` stands on ground `height` (Callable(x, z) -> y): [y, plinth], `plinth` how far the
## ground falls away under it (m). Most sink to the lowest ground under them so they never float; an
## outpost's deck sits on the highest ground under its walls, so no slope pokes through its floor, on a
## rock plinth down to the lowest.
static func seat(p: Dictionary, height: Callable) -> Array:
	var at := Vector2(float(p.x), float(p.z))
	var lowest: float = height.call(at.x, at.y)
	var highest := lowest
	var spots: Array[Vector2] = []
	if p.kind == "outpost":
		var half := OUTPOST_INSIDE + Vector2(0.3, 0.3)
		for sx: float in [-1.0, 0.0, 1.0]:
			for sz: float in [-1.0, 0.0, 1.0]:
				spots.append(Vector2(sx * half.x, sz * half.y).rotated(-float(p.yaw)))
	else:
		for i in 4:
			spots.append(Vector2.from_angle(TAU * i / 4.0) * 0.8)
	for d in spots:
		var h: float = height.call(at.x + d.x, at.y + d.y)
		lowest = minf(lowest, h)
		highest = maxf(highest, h)
	if p.kind == "outpost":
		return [highest + 0.02, highest - lowest]
	return [lowest - 0.05, 0.0]


static func label(kind: String) -> String:
	return KINDS[kind][2]


static func _pick(roll: float) -> String:
	var total := 0.0
	for kind: String in KINDS:
		total += float(KINDS[kind][0])
		if roll < total:
			return kind
	return KINDS.keys().back()
