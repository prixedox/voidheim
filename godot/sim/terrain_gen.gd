## The moon's shape, from its seed: heights and geological regions. Pure (no nodes), safe to call from
## worker threads, deterministic for a seed.
##
## The moon is dead when you land: basalt plains, crater fields, frozen highlands, sulphur dunes and deep
## canyons. Low ground forms basins that terraforming later fills with water.
class_name TerrainGen
extends RefCounted

enum Region { BASALT, CRATERS, ICE, DUNES, CANYONS }

const REGION_NAMES: Array[String] = ["Basalt Plains", "Crater Fields", "Frozen Highlands", "Sulphur Dunes", "Rift Canyons"]
## Beyond this distance from the centre is the void storm's edge (metres).
const RADIUS := 1600.0
## The landing site is flattened so you start on level ground (metres).
const LANDING_FLAT := 14.0
## Region cells are about this wide (metres).
const REGION_SIZE := 320.0
## The landing site's plains reach this far from the centre (metres), whatever the regions around do.
const HOME_PLAINS := REGION_SIZE * 0.45
## How far into a region (in the border noise's units) its relief takes to rise to full.
const BORDER_BLEND := 0.35
## Crater cells are about this wide (metres); not every cell holds a crater.
const CRATER_CELL := 140.0

var world_seed: int
## Which body of the system this land is (decides its resources and creatures).
var body: String
var _base := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _warp := FastNoiseLite.new()
var _region_cells := FastNoiseLite.new()
var _region_border := FastNoiseLite.new()
var _crater_dist := FastNoiseLite.new()
var _crater_value := FastNoiseLite.new()
var _crater_border := FastNoiseLite.new()
## The Shard Belt's spires: which shard a point is on, and how near its edge.
var _shard_value := FastNoiseLite.new()
var _shard_edge := FastNoiseLite.new()
## On a void body (SolarSystem "void"), the gaps between shards fall away to this depth (metres); below
## VOID_DEPTH you are lost to the dark.
const VOID_FLOOR := -90.0
const VOID_DEPTH := -60.0
## Shards are about this wide (metres).
const SHARD_SIZE := 46.0
## Whether this land is a void body's shards, looked up once: height() runs on worker threads.
var _void := false
## Ground dug away by drills: metres sunk at the points of a DIG_STEP grid ({Vector2i: depth}), blended
## between them. Written on the main thread, read by height() on worker threads, so behind a lock.
const DIG_STEP := 1.5
## No hole goes deeper than this (metres).
const DIG_MAX := 8.0
## What one dig takes by tool: a ship drill's per stone it grinds, a hand drill's per blow on bare
## ground: {tool: [radius, depth]} (metres).
const DIGS := {"ship": [1.8, 0.3], "hand": [0.9, 0.12]}
var _dug := {}
var _dug_any := false
var _dig_lock := Mutex.new()
## The canyons' caves (RegionFeatures.caves): the ground under their halls is levelled to their floors.
## Read once from the uncarved land when made, then only read (height() runs on worker threads).
var _caves: Array[Dictionary] = []
## Past this from a cave's middle (m) its carving can't reach.
const CAVE_REACH := 64.0


func _init(for_seed: int, on_body: String = "outhold") -> void:
	world_seed = for_seed
	body = on_body
	_void = SolarSystem.is_void(on_body)
	_base.noise_type = FastNoiseLite.TYPE_PERLIN
	_base.seed = for_seed
	_base.frequency = 1.0 / 900.0
	_base.fractal_octaves = 3
	_hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hills.seed = for_seed + 6
	_hills.frequency = 1.0 / 220.0
	_hills.fractal_octaves = 3
	_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail.seed = for_seed + 1
	_detail.frequency = 1.0 / 60.0
	_detail.fractal_octaves = 4
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_ridge.seed = for_seed + 2
	_ridge.frequency = 1.0 / 420.0
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 4
	_warp.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_warp.seed = for_seed + 3
	_warp.frequency = 1.0 / 260.0
	for n: FastNoiseLite in [_region_cells, _region_border, _crater_dist, _crater_value, _crater_border]:
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
		n.cellular_jitter = 0.85
	for n: FastNoiseLite in [_region_cells, _region_border]:
		n.seed = for_seed + 4
		n.frequency = 1.0 / REGION_SIZE
	_region_cells.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	_region_border.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	for n: FastNoiseLite in [_crater_dist, _crater_value, _crater_border]:
		n.seed = for_seed + 5
		n.cellular_jitter = 0.6
		n.frequency = 1.0 / CRATER_CELL
		n.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	_crater_dist.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	_crater_value.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	_crater_border.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	for n: FastNoiseLite in [_shard_value, _shard_edge]:
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
		n.cellular_jitter = 0.9
		n.seed = for_seed + 8
		n.frequency = 1.0 / SHARD_SIZE
	_shard_value.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	_shard_edge.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	_caves = RegionFeatures.caves(self)


## Which region a point belongs to. Borders are warped so they meander instead of running straight.
## The landing site always sits on the basalt plains.
func region(x: float, z: float) -> Region:
	if Vector2(x, z).length() < HOME_PLAINS:
		return Region.BASALT
	var w := _warp.get_noise_2d(x, z) * 60.0
	var v := _region_cells.get_noise_2d(x + w, z - w)
	return int(floorf((v * 0.5 + 0.5) * Region.size() * 0.9999)) as Region


## 0 on a border between regions … 1 well inside one: each region's relief fades out toward its edges, so
## neighbouring regions meet on common ground instead of at a cliff.
func region_inside(x: float, z: float, blend: float = BORDER_BLEND) -> float:
	var w := _warp.get_noise_2d(x, z) * 60.0
	var gap := (_region_border.get_noise_2d(x + w, z - w) + 1.0) * 0.5
	# The home plains' round edge is a border too.
	var home := smoothstep(HOME_PLAINS, HOME_PLAINS + 70.0, Vector2(x, z).length())
	return smoothstep(0.0, blend, gap) * home


## Whether the straight line from `a` to `b` stays above the ground (sampled every `step` metres, with
## `margin` of slack): line of sight that needs no collision, so it holds anywhere, not only where the
## physics ground is loaded around the host.
func clear_line(a: Vector3, b: Vector3, step: float = 2.0, margin: float = 0.3) -> bool:
	var n := int(ceilf(a.distance_to(b) / step))
	for i in range(1, n):
		var p := a.lerp(b, float(i) / float(n))
		if p.y < height(p.x, p.z) - margin:
			return false
	return true


## Ground height in metres at a point.
func height(x: float, z: float) -> float:
	var r := region(x, z)
	var h := _ground(x, z) + _detail.get_noise_2d(x, z) * 1.6
	var relief := 0.0
	match r:
		Region.ICE:
			relief = 20.0 + absf(_ridge.get_noise_2d(x, z)) * 45.0
		Region.CANYONS:
			# Ridged noise inverted: winding cuts between high mesas.
			relief = 8.0 - pow(1.0 - absf(_ridge.get_noise_2d(x, z)), 3.0) * 21.0
		Region.DUNES:
			relief = sin((x + _warp.get_noise_2d(z, x) * 80.0) / 11.0) * 1.4
		Region.CRATERS:
			relief = _crater(x, z, 1.0)
		_:
			relief = _crater(x, z, 0.35)
	# The highlands climb from further in, so their slopes stay walkable.
	h += relief * region_inside(x, z, BORDER_BLEND * 2.0 if r == Region.ICE else BORDER_BLEND)
	if _void:
		h = _shard(x, z, h)
	h = lerpf(h, _landing_height(), _landing_weight(x, z))
	for c: Dictionary in _caves:
		if absf(x - float(c.x)) < CAVE_REACH and absf(z - float(c.z)) < CAVE_REACH:
			h = RegionFeatures.carve(c, x, z, h)
	return h - dug_at(x, z) if _dug_any else h


## How deep the ground has been dug at a point (metres), blended between the dig grid's points.
func dug_at(x: float, z: float) -> float:
	var fx := x / DIG_STEP
	var fz := z / DIG_STEP
	var i := floori(fx)
	var j := floori(fz)
	var tx := fx - i
	var tz := fz - j
	_dig_lock.lock()
	var a: float = _dug.get(Vector2i(i, j), 0.0)
	var b: float = _dug.get(Vector2i(i + 1, j), 0.0)
	var c: float = _dug.get(Vector2i(i, j + 1), 0.0)
	var d: float = _dug.get(Vector2i(i + 1, j + 1), 0.0)
	_dig_lock.unlock()
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


## Dig a bowl `depth` metres deep at its middle and `radius` wide at (x, z), never past DIG_MAX. Returns
## the ground it changed (x, z), for the terrain to redraw.
func dig(x: float, z: float, radius: float, depth: float) -> Rect2:
	var lo := Vector2i(floori((x - radius) / DIG_STEP), floori((z - radius) / DIG_STEP))
	var hi := Vector2i(ceili((x + radius) / DIG_STEP), ceili((z + radius) / DIG_STEP))
	_dig_lock.lock()
	for j in range(lo.y, hi.y + 1):
		for i in range(lo.x, hi.x + 1):
			var t := Vector2(i * DIG_STEP - x, j * DIG_STEP - z).length() / radius
			if t < 1.0:
				var p := Vector2i(i, j)
				_dug[p] = minf(DIG_MAX, float(_dug.get(p, 0.0)) + depth * (1.0 - t * t))
	_dug_any = not _dug.is_empty()
	_dig_lock.unlock()
	return Rect2(lo.x * DIG_STEP, lo.y * DIG_STEP, (hi.x - lo.x) * DIG_STEP, (hi.y - lo.y) * DIG_STEP)


## What has been dug, for the save: {"i:j": depth in centimetres}.
func dug_save() -> Dictionary:
	var out := {}
	_dig_lock.lock()
	for p: Vector2i in _dug:
		out["%d:%d" % [p.x, p.y]] = roundi(float(_dug[p]) * 100.0)
	_dig_lock.unlock()
	return out


## Put back what dug_save() gave (checked by SaveData.valid_dug).
func load_dug(saved: Dictionary) -> void:
	_dig_lock.lock()
	_dug.clear()
	for k: String in saved:
		var parts := k.split(":")
		_dug[Vector2i(int(parts[0]), int(parts[1]))] = float(saved[k]) / 100.0
	_dug_any = not _dug.is_empty()
	_dig_lock.unlock()


## A void body's land: spires of rock, each standing at its own height over the land's shape, with gaps
## between them falling away to VOID_FLOOR.
func _shard(x: float, z: float, h: float) -> float:
	var top := h * 0.5 + _shard_value.get_noise_2d(x, z) * 16.0
	var edge := _shard_edge.get_noise_2d(x, z) + 1.0
	# The landing shard is whole for 60 m round, so a ship arriving overhead (Main.travel) has ground.
	var home := 1.0 - smoothstep(60.0, 75.0, Vector2(x, z).length())
	return lerpf(VOID_FLOOR, top, maxf(smoothstep(0.03, 0.09, edge), home))


func is_void() -> bool:
	return _void


## Whether the ground at a point is the void between shards: nothing stands or lies there.
func void_at(x: float, z: float) -> bool:
	return _void and height(x, z) < VOID_DEPTH


## Shape of the crater (if any) whose cell holds the point: a bowl sunk below the plain with a raised rim.
func _crater(x: float, z: float, chance: float) -> float:
	var pick := _crater_value.get_noise_2d(x, z) * 0.5 + 0.5
	if pick > chance:
		return 0.0
	# Distance to the cell's centre, in units of half a cell.
	var d := (_crater_dist.get_noise_2d(x, z) + 1.0) * 0.5 * 2.2
	var size := 0.25 + 0.25 * fmod(pick * 7.13, 1.0)
	var t := d / size
	var depth := 22.0 * size
	var shape := -depth * (1.0 - t * t) + depth * 0.25 * t * t * t if t < 1.0 else depth * 0.25 * exp(-(t - 1.0) * 5.0)
	# Whatever reaches a cell's edge fades there, so a crater never ends in a step.
	var gap := (_crater_border.get_noise_2d(x, z) + 1.0) * 0.5
	return shape * smoothstep(0.0, 0.15, gap)


## Rolling land under every region: broad rises and basins, and hills on them.
func _ground(x: float, z: float) -> float:
	return _base.get_noise_2d(x, z) * 42.0 + _hills.get_noise_2d(x, z) * 8.0


func _landing_height() -> float:
	return _ground(0.0, 0.0)


func _landing_weight(x: float, z: float) -> float:
	return 1.0 - smoothstep(LANDING_FLAT, LANDING_FLAT * 3.0, Vector2(x, z).length())


## Ground normal from the height field, sampled `e` metres either side.
func normal(x: float, z: float, e: float = 1.0) -> Vector3:
	var dx := height(x + e, z) - height(x - e, z)
	var dz := height(x, z + e) - height(x, z - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()
