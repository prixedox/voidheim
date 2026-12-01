## Each region's signature place, so a region is worth the walk and not just a colour: geyser fields on
## the dunes, smoking fumaroles on the basalt plains, glowing crystal grottoes in the ice fields, caves
## you walk into in the canyons (a mouth in a rock hill, a chamber, a den and a crystal grotto; the ground
## is levelled under their halls, see carve) and fresh impact sites in the craters. Placed by the seed on a jittered grid like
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
	"cave": {"name": "Cave", "vents": 0, "reach": 26.0, "nodes": 5},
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

## A cave's halls in its own frame (x across, z out of its mouth; metres): [from, to, radius at the floor].
## The same layout as tools/blender/cave.py's HALLS (art/cave.glb): the mouth tunnel, the main chamber, the
## passage to the den, the den, the passage to the grotto and the grotto. Layout 0 of CAVE_LAYOUTS.
const CAVE_HALLS := [
	[Vector2(0.0, 16.0), Vector2(0.5, 5.0), 2.4],
	[Vector2(0.5, 0.0), Vector2(0.5, 0.0), 7.0],
	[Vector2(-4.0, -4.0), Vector2(-8.5, -10.5), 2.0],
	[Vector2(-10.0, -13.5), Vector2(-10.0, -13.5), 5.0],
	[Vector2(5.0, -4.5), Vector2(9.5, -9.0), 1.9],
	[Vector2(11.0, -12.0), Vector2(11.0, -12.0), 4.5],
]
## Every cave's layout, picked by its id (`cave_layout`): {halls (as CAVE_HALLS, in the same order: mouth,
## chamber, den passage, den, grotto passage, grotto), ore, crystal (where its rich nodes lie), model (the
## glb tools/blender/cave.py builds for it with --layout)}. All share the mouth tunnel and main chamber, so
## the mouth's light and floor work the same; the back halls differ. Layout 1 has the den off the right and
## the grotto off the left; layout 2 runs a long passage straight back to a deep den, the grotto off the left.
const CAVE_LAYOUTS := [
	{"halls": CAVE_HALLS, "ore": [Vector2(-3.5, 2.5), Vector2(4.5, 1.5), Vector2(-11.5, -15.5)],
		"crystal": [Vector2(12.2, -13.4), Vector2(9.6, -12.6)], "model": "res://art/cave.glb"},
	{"halls": [
		[Vector2(0.0, 16.0), Vector2(0.5, 5.0), 2.4],
		[Vector2(0.5, 0.0), Vector2(0.5, 0.0), 7.0],
		[Vector2(5.0, -4.0), Vector2(9.0, -10.0), 2.0],
		[Vector2(10.5, -13.5), Vector2(10.5, -13.5), 5.0],
		[Vector2(-4.0, -4.5), Vector2(-8.5, -9.0), 1.9],
		[Vector2(-10.0, -12.0), Vector2(-10.0, -12.0), 4.5],
	], "ore": [Vector2(4.5, 2.5), Vector2(-3.5, 1.5), Vector2(12.0, -15.5)],
		"crystal": [Vector2(-11.2, -13.4), Vector2(-8.6, -12.6)], "model": "res://art/cave_b.glb"},
	{"halls": [
		[Vector2(0.0, 16.0), Vector2(0.5, 5.0), 2.4],
		[Vector2(0.5, 0.0), Vector2(0.5, 0.0), 7.0],
		[Vector2(0.5, -6.0), Vector2(0.5, -14.0), 2.1],
		[Vector2(0.5, -19.0), Vector2(0.5, -19.0), 5.2],
		[Vector2(-6.0, -2.0), Vector2(-11.0, -4.0), 1.9],
		[Vector2(-15.0, -5.5), Vector2(-15.0, -5.5), 4.5],
	], "ore": [Vector2(-3.5, 2.5), Vector2(4.5, 1.5), Vector2(1.5, -21.0)],
		"crystal": [Vector2(-16.5, -7.0), Vector2(-13.8, -3.6)], "model": "res://art/cave_c.glb"},
]
## A cave's floor is raised until the land over its halls stands no more than CAVE_TOP above it, so on a
## steep slope its rock still caps the halls rather than sitting in a scooped hollow (the mouth gets a ramp).
const CAVE_TOP := 6.0
const CAVE_RAISE := 12.0
## The cave's floor is the ground at its mouth, this far out (its frame).
const CAVE_MOUTH := Vector2(0.0, 15.0)
## The ground is levelled this far past a hall's wall, so it never pokes through the rock's foot; beyond,
## it rises or falls back to the land no steeper than CAVE_SLOPE (m per m).
const CAVE_MARGIN := 0.75
const CAVE_SLOPE := 0.7
## Inside, daylight fades out from CAVE_LIT (z, its frame) at the mouth to none past CAVE_DARK; a hall's roof
## is at most CAVE_ROOF over the floor.
const CAVE_LIT := 14.0
const CAVE_DARK := 5.0
const CAVE_ROOF := 7.0
## Where a cave's rich nodes lie (its frame): the region's best ore in the main chamber and the den, crystal
## in the grotto.
## (Layout 0's; see CAVE_LAYOUTS.)
const CAVE_ORE := [Vector2(-3.5, 2.5), Vector2(4.5, 1.5), Vector2(-11.5, -15.5)]
const CAVE_CRYSTAL := [Vector2(12.2, -13.4), Vector2(9.6, -12.6)]
## A den in the cave's den at this chance, of DEN_SIZE creatures, standing round its middle.
const DEN_CHANCE := 0.7
const DEN_SIZE := Vector2i(2, 3)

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
	if kind == "cave":
		return _lay_out_cave(id, at, rng, rich, gen)
	for n in int(def.nodes):
		var r := rng.randf_range(4.0, float(def.reach))
		var p := at + Vector2.from_angle(yaw + 0.6 + TAU * n / float(def.nodes)) * r
		nodes.append({"id": "%s:%d" % [id, n], "kind": rich, "x": p.x, "z": p.y, "yaw": rng.randf() * TAU})
	return {"id": id, "kind": kind, "x": at.x, "z": at.y, "yaw": yaw, "vents": vents, "nodes": nodes}


## A cave: its mouth faces downhill (where the ground out to 34 m stays lowest), its floor is the ground at the mouth, its
## rich nodes lie in its chambers and, by the seed, a den of the region's fighters waits at the back:
## {…, floor, den: [{id, kind, x, z}]}. Read from the land before any cave is carved into it.
static func _lay_out_cave(id: String, at: Vector2, rng: RandomNumberGenerator, rich: String, gen: TerrainGen) -> Dictionary:
	var out := Vector2.UP
	var low := INF
	for i in 16:
		var d := Vector2.from_angle(TAU * i / 16.0)
		# The way whose highest ground from the mouth out to 34 m is lowest, so the mouth isn't hidden
		# behind a rise.
		var high := -INF
		for r: float in [14.0, 20.0, 27.0, 34.0]:
			var p := at + d * r
			high = maxf(high, gen.height(p.x, p.y))
		if high < low:
			low = high
			out = d
	var vents: Array[Vector2] = []
	var layout := cave_layout(id)
	var f := {"id": id, "kind": "cave", "x": at.x, "z": at.y, "yaw": atan2(out.x, out.y), "vents": vents, "layout": layout}
	var mouth := to_world(f, CAVE_MOUTH)
	f.floor = gen.height(mouth.x, mouth.y)
	# On a steep slope the land over the back halls stands far above the mouth: raise the floor so the rock
	# still caps it, but by no more than CAVE_RAISE, so the ramp out of its mouth stays inside the carving's reach.
	var lowest := float(f.floor)
	for h: Array in halls(f):
		for t: float in [0.0, 0.5, 1.0]:
			var p := to_world(f, (h[0] as Vector2).lerp(h[1], t))
			f.floor = maxf(float(f.floor), gen.height(p.x, p.y) - CAVE_TOP)
	f.floor = minf(float(f.floor), lowest + CAVE_RAISE)
	var nodes: Array[Dictionary] = []
	var def: Dictionary = CAVE_LAYOUTS[layout]
	var ores: Array = def.ore
	var spots: Array = ores + (def.crystal as Array)
	for n in spots.size():
		var p := to_world(f, spots[n])
		nodes.append({"id": "%s:%d" % [id, n], "kind": rich if n < ores.size() else "crystal", "x": p.x, "z": p.y, "yaw": rng.randf() * TAU})
	f.nodes = nodes
	var den: Array[Dictionary] = []
	var kinds := Creatures.vault_guards(gen.body)
	var local := Creatures.for_region(gen.region(at.x, at.y), true, gen.body).filter(func(k: String) -> bool: return kinds.has(k))
	if not local.is_empty():
		kinds.assign(local)
	if rng.randf() < DEN_CHANCE and not kinds.is_empty():
		var centre: Vector2 = halls(f)[3][0]
		for i in rng.randi_range(DEN_SIZE.x, DEN_SIZE.y):
			var p := to_world(f, centre + Vector2.from_angle(TAU * i / 3.0 + rng.randf()) * rng.randf_range(1.0, 2.5))
			den.append({"id": "%s:den:%d" % [id, i], "kind": kinds[rng.randi() % kinds.size()], "x": p.x, "z": p.y})
	f.den = den
	return f


## A point in cave `f`'s own frame (x across, z out of its mouth) on the world's ground (x, z), and back.
static func to_world(f: Dictionary, local: Vector2) -> Vector2:
	var p := Vector3(local.x, 0, local.y).rotated(Vector3.UP, float(f.yaw))
	return Vector2(f.x + p.x, f.z + p.z)


static func to_local(f: Dictionary, at: Vector2) -> Vector2:
	var p := Vector3(at.x - float(f.x), 0, at.y - float(f.z)).rotated(Vector3.UP, -float(f.yaw))
	return Vector2(p.x, p.z)


## Which of CAVE_LAYOUTS the cave `id` has: fixed by its id, so every copy of the world agrees.
static func cave_layout(id: String) -> int:
	return absi(hash(id + ":layout")) % CAVE_LAYOUTS.size()


## Cave `f`'s halls (CAVE_HALLS' shape); a cave from before layouts has layout 0's.
static func halls(f: Dictionary) -> Array:
	return CAVE_LAYOUTS[int(f.get("layout", 0))].halls


## How far `local` (a cave's frame) lies outside its halls (m; 0 or less inside, measured to the wall);
## `layout` picks CAVE_LAYOUTS (0, CAVE_HALLS, by default).
static func hall_gap(local: Vector2, layout: int = 0) -> float:
	var gap := INF
	for h: Array in CAVE_LAYOUTS[layout].halls:
		var a: Vector2 = h[0]
		var b: Vector2 = h[1]
		var t := 0.0 if a == b else clampf((local - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		gap = minf(gap, local.distance_to(a.lerp(b, t)) - float(h[2]))
	return gap


## The caves of the world `gen` makes, for its height field: [{x, z, yaw, floor}].
static func caves(gen: TerrainGen) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f: Dictionary in of(gen):
		if f.kind == "cave":
			out.append({"x": f.x, "z": f.z, "yaw": f.yaw, "floor": f.floor, "layout": f.layout})
	return out


## Ground height `h` at (x, z) with cave `c` carved in: level with its floor under its halls (and
## CAVE_MARGIN past), and back to the land no steeper than CAVE_SLOPE.
static func carve(c: Dictionary, x: float, z: float, h: float) -> float:
	var gap := maxf(0.0, hall_gap(to_local(c, Vector2(x, z)), int(c.get("layout", 0))) - CAVE_MARGIN)
	return clampf(h, float(c.floor) - gap * CAVE_SLOPE, float(c.floor) + gap * CAVE_SLOPE)


## Whether (x, z) lies under a cave's rock or in its halls (within CAVE_WALL of a hall), where the plain
## nodes, boulders and the like don't go.
const CAVE_WALL := 4.5


static func under_cave(gen: TerrainGen, x: float, z: float) -> bool:
	for f: Dictionary in of(gen):
		if f.kind == "cave" and Vector2(f.x, f.z).distance_to(Vector2(x, z)) < float(KINDS.cave.reach) + CAVE_WALL and hall_gap(to_local(f, Vector2(x, z)), int(f.layout)) < CAVE_WALL:
			return true
	return false


## The caves whose rock reaches within `pad` m of the square from `lo` to `hi` (world x, z): the few a patch
## of ground needs to ask `in_cave` of.
static func caves_near(gen: TerrainGen, lo: Vector2, hi: Vector2, pad: float = 0.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r := float(KINDS.cave.reach) + CAVE_WALL + pad
	for f: Dictionary in of(gen):
		if f.kind == "cave" and f.x > lo.x - r and f.x < hi.x + r and f.z > lo.y - r and f.z < hi.y + r:
			out.append(f)
	return out


## Whether (x, z) lies under the rock or in the halls of one of `caves` (from caves_near): no plants
## grow there, terraformed or not.
static func in_cave(caves: Array[Dictionary], x: float, z: float) -> bool:
	for f in caves:
		if hall_gap(to_local(f, Vector2(x, z)), int(f.layout)) < CAVE_WALL:
			return true
	return false


## How dark it is at `at` inside a cave: 0 outside or by its mouth, 1 deep in.
static func cave_dark(gen: TerrainGen, at: Vector3) -> float:
	for f: Dictionary in of(gen):
		if f.kind != "cave" or Vector2(f.x, f.z).distance_to(Vector2(at.x, at.z)) > float(KINDS.cave.reach):
			continue
		var local := to_local(f, Vector2(at.x, at.z))
		if hall_gap(local, int(f.layout)) <= 0.0 and at.y < float(f.floor) + CAVE_ROOF:
			return smoothstep(CAVE_LIT, CAVE_DARK, local.y)
	return 0.0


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
