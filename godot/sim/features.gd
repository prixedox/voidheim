## Each region's signature place, so a region is worth the walk and not just a colour: geyser fields on
## the dunes, smoking fumaroles on the basalt plains, glowing crystal grottoes in the ice fields, cave
## mounds in the canyons and fresh impact sites in the craters. Placed by the seed on a jittered grid like
## the landmarks, each where its region lies, and each with its own rich nodes (see Nodes.in_cell). Vents
## warm whoever stands by them at night; geysers erupt on a clock every player shares, throwing anyone on
## top skyward and scalding them. Pure.
class_name RegionFeatures
extends RefCounted

## One feature at most per square this wide (m), with this chance; none within CLEAR of the landing site,
## nor within KEEP of a wreck or a lair.
const CELL := 300.0
const CHANCE := 0.55
const CLEAR := 160.0
const KEEP := 60.0
const BY_REGION := {
	TerrainGen.Region.DUNES: "geysers",
	TerrainGen.Region.BASALT: "fumaroles",
	TerrainGen.Region.ICE: "grotto",
	TerrainGen.Region.CANYONS: "cave",
	TerrainGen.Region.CRATERS: "impact",
}
## kind -> {name, vents (how many), reach (m from the centre to its edge), nodes (how many rich nodes)}
const KINDS := {
	"geysers": {"name": "Geyser Field", "vents": 4, "reach": 18.0, "nodes": 3},
	"fumaroles": {"name": "Fumaroles", "vents": 5, "reach": 16.0, "nodes": 2},
	"grotto": {"name": "Crystal Grotto", "vents": 0, "reach": 16.0, "nodes": 4},
	"cave": {"name": "Cave Mound", "vents": 0, "reach": 22.0, "nodes": 4},
	"impact": {"name": "Impact Site", "vents": 0, "reach": 20.0, "nodes": 4},
}
## A geyser erupts for BURST seconds every PERIOD, each vent at its own offset in the cycle.
const PERIOD := 14.0
const BURST := 3.0
## Standing within VENT_REACH (m) of an erupting geyser throws you up at LAUNCH (m/s) and scalds you.
const VENT_REACH := 2.2
const LAUNCH := 16.0
const SCALD := 12.0
## Any vent warms you this close (m), like a heater.
const WARM_REACH := 7.0

static var _cache := {}


## The features of the world `gen` makes: [{id, kind, x, z, yaw, vents: [Vector2], nodes: [{id, kind, x,
## z, yaw}]}]. Worked out once per world and kept.
static func of(gen: TerrainGen) -> Array[Dictionary]:
	var key := "%d:%s" % [gen.world_seed, gen.body]
	if _cache.has(key):
		return _cache[key]
	var keep: Array[Vector2] = []
	for w: Dictionary in Wrecks.of(gen):
		keep.append(Vector2(w.x, w.z))
	for b: String in Bosses.DEFS:
		var lair: Variant = Bosses.lair(gen, b) if Bosses.DEFS[b].body == gen.body else null
		if lair != null:
			keep.append(lair as Vector2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.world_seed, gen.body, "features"])
	var out: Array[Dictionary] = []
	var cells := ceili(TerrainGen.RADIUS / CELL)
	for i in range(-cells, cells):
		for j in range(-cells, cells):
			# Rolled for every square, so one being skipped never shifts the rest.
			var roll := rng.randf()
			var at := Vector2((i + rng.randf_range(0.2, 0.8)) * CELL, (j + rng.randf_range(0.2, 0.8)) * CELL)
			var yaw := rng.randf() * TAU
			var spin := rng.randi()
			if roll >= CHANCE or at.length() > TerrainGen.RADIUS - 120.0 or at.length() < CLEAR or gen.void_at(at.x, at.y):
				continue
			if keep.any(func(p: Vector2) -> bool: return p.distance_to(at) < KEEP):
				continue
			var kind: String = BY_REGION[gen.region(at.x, at.y)]
			out.append(_lay_out("f%d_%d" % [i, j], kind, at, yaw, spin, gen))
	_cache[key] = out
	return out


## The vents and rich nodes of one feature, set round its centre.
static func _lay_out(id: String, kind: String, at: Vector2, yaw: float, spin: int, gen: TerrainGen) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = spin
	var def: Dictionary = KINDS[kind]
	var vents: Array[Vector2] = []
	for v in int(def.vents):
		vents.append(at + Vector2.from_angle(yaw + TAU * v / float(def.vents)) * rng.randf_range(5.0, float(def.reach) * 0.7))
	var nodes: Array[Dictionary] = []
	var rich := rich_node(kind, gen.body, gen.region(at.x, at.y))
	for n in int(def.nodes):
		# Inside a cave the nodes lie deep in the mound; elsewhere round the rim.
		var r := rng.randf_range(2.0, 7.0) if kind == "cave" else rng.randf_range(4.0, float(def.reach))
		var p := at + Vector2.from_angle(yaw + 0.6 + TAU * n / float(def.nodes)) * r
		nodes.append({"id": "%s:%d" % [id, n], "kind": rich, "x": p.x, "z": p.y, "yaw": rng.randf() * TAU})
	return {"id": id, "kind": kind, "x": at.x, "z": at.y, "yaw": yaw, "vents": vents, "nodes": nodes}


## What a feature's rich nodes are: sulphur round vents, crystal in a grotto, meteorites at an impact,
## and in a cave the region's best ore (the first kind in its table that isn't plain rock).
static func rich_node(kind: String, body: String, region: TerrainGen.Region) -> String:
	match kind:
		"geysers", "fumaroles":
			return "sulphur"
		"grotto":
			return "crystal"
		"impact":
			return "meteor"
	for entry: Array in Nodes.BY_BODY[body][region]:
		if entry[0] != "rock" and entry[0] != "":
			return entry[0]
	return "rock"


## Whether vent `i` of the geyser field `id` is erupting at world time `time` (s).
static func erupting(id: String, i: int, time: float) -> bool:
	var offset := float(absi(hash([id, i])) % 1000) / 1000.0 * PERIOD
	return fmod(time + offset, PERIOD) < BURST


## The rich nodes of every feature that lie in node cell (cx, cz).
static func nodes_in_cell(gen: TerrainGen, cx: int, cz: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f: Dictionary in of(gen):
		if absf(float(f.x) - (cx + 0.5) * Nodes.CELL) > float(KINDS[f.kind].reach) + Nodes.CELL or absf(float(f.z) - (cz + 0.5) * Nodes.CELL) > float(KINDS[f.kind].reach) + Nodes.CELL:
			continue
		for n: Dictionary in f.nodes:
			if floori(float(n.x) / Nodes.CELL) == cx and floori(float(n.z) / Nodes.CELL) == cz:
				out.append(n)
	return out


## The feature whose edge `at` (x, z) lies inside, or {}.
static func at_spot(gen: TerrainGen, at: Vector2) -> Dictionary:
	for f: Dictionary in of(gen):
		if Vector2(f.x, f.z).distance_to(at) <= float(KINDS[f.kind].reach):
			return f
	return {}


## Whether a vent of any feature warms `at` (x, z).
static func warms(gen: TerrainGen, at: Vector2) -> bool:
	for f: Dictionary in of(gen):
		if Vector2(f.x, f.z).distance_to(at) <= float(KINDS[f.kind].reach) + WARM_REACH and (f.vents as Array).any(func(v: Vector2) -> bool: return v.distance_to(at) <= WARM_REACH):
			return true
	return false
