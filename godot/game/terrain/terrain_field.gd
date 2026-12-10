## The ground, streamed: a quadtree of square tiles over the moon, each a 32-cell grid. Near the player it
## splits down to 1.5 m cells; far away a few big coarse tiles cover the land. Tiles are sampled on worker
## threads; until a finer set is ready the coarser tile it replaces stays up, so the ground never has holes.
## Skirts hang from every tile's rim to hide the steps between levels. The finest tiles get collision.
class_name TerrainField
extends Node3D

const CELLS := 32
const N := CELLS + 1
const LEAF_SIZE := 48.0
const MAX_DEPTH := 7
const ROOT_SIZE := LEAF_SIZE * 128.0
## A tile splits while the focus is within this many of its widths of its centre.
const SPLIT := 2.2
## Tiles being built at once.
const IN_FLIGHT := 6
## Seconds a tile can go unseen before it's freed.
const KEEP := 30.0
## Ground drawn past the moon's edge, under the void storm (metres).
const EDGE_MARGIN := 120.0

var gen: TerrainGen
var material: Material
var _tiles := {}
var _pending := {}
var _queue: Array[Vector3i] = []
var _busy := 0
var _clock := 0.0
var _done_mutex := Mutex.new()
var _done: Array[Dictionary] = []
var _task_ids: Array[int] = []
var _last_focus := Vector3(INF, 0, 0)
var _since_cover := 0.0
## Tiles asked for again while already being built: the heights they were sampled from have changed.
var _redo := {}


func _init(terrain: TerrainGen, ground_material: Material) -> void:
	gen = terrain
	material = ground_material
	# The root is built at once, so there is always ground to stand on.
	var root := Vector3i(0, 0, 0)
	_add_tile(root, _sample(root))


## Show the tiles that cover the moon as seen from `focus`, and ask for the ones needed next.
func update_focus(delta: float, focus: Vector3) -> void:
	_clock += delta
	_done_mutex.lock()
	var arrived := _done.duplicate()
	_done.clear()
	_done_mutex.unlock()
	_task_ids = _task_ids.filter(func(id: int) -> bool: return not WorkerThreadPool.is_task_completed(id))
	for job: Dictionary in arrived:
		_busy -= 1
		_pending.erase(job.key)
		if _tiles.has(job.key):
			_free(job.key)
		_add_tile(job.key, job.data)
		if _redo.has(job.key):
			_redo.erase(job.key)
			_pending[job.key] = true
			_queue.append(job.key)
	# Walking the tree is the costly part: only when you've moved a little, a tile arrived, or now and then.
	_since_cover += delta
	if arrived.is_empty() and focus.distance_to(_last_focus) < 2.0 and _since_cover < 0.5:
		return
	_last_focus = focus
	_since_cover = 0.0
	var shown := {}
	_cover(Vector3i(0, 0, 0), focus, shown)
	for key: Vector3i in _tiles.keys():
		var tile: Dictionary = _tiles[key]
		var mesh: MeshInstance3D = tile.mesh
		mesh.visible = shown.has(key)
		if mesh.visible:
			tile.seen = _clock
		elif key.x > 0 and _clock - float(tile.seen) > KEEP:
			_free(key)
	_queue.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return builds_before(a, b, focus))
	while _busy < IN_FLIGHT and not _queue.is_empty():
		var key: Vector3i = _queue.pop_front()
		_busy += 1
		_task_ids.append(WorkerThreadPool.add_task(_build_job.bind(key)))


## Jobs still running hold this field's generator; they finish before it goes.
func _exit_tree() -> void:
	for id in _task_ids:
		WorkerThreadPool.wait_for_task_completion(id)
	_task_ids.clear()


func _build_job(key: Vector3i) -> void:
	var data := _sample(key)
	_done_mutex.lock()
	_done.append({"key": key, "data": data})
	_done_mutex.unlock()


## v14 N2: which of two tiles to build first, with `focus` where the player is. The finest tiles under and
## beside the focus come first: only they carry collision, and the pilot waits on the ground under it
## (the root, built at once, covers the land meanwhile). Then coarse levels first, nearest first, so each
## level fills in whole before the next refines it. Finest-last kept a pilot asleep 2.5 s alone, 6-8 s on a
## busy machine.
static func builds_before(a: Vector3i, b: Vector3i, focus: Vector3) -> bool:
	var a_under := a.x == MAX_DEPTH and _distance(a, focus) < LEAF_SIZE
	var b_under := b.x == MAX_DEPTH and _distance(b, focus) < LEAF_SIZE
	if a_under != b_under:
		return a_under
	return a.x < b.x if a.x != b.x else _distance(a, focus) < _distance(b, focus)


## Corner (x, z) and grid spacing of a tile; the root's corner is (-ROOT_SIZE / 2, -ROOT_SIZE / 2).
static func _place(key: Vector3i) -> Vector3:
	var size := ROOT_SIZE / float(1 << key.x)
	return Vector3(-ROOT_SIZE * 0.5 + key.y * size, -ROOT_SIZE * 0.5 + key.z * size, size / CELLS)


static func _distance(key: Vector3i, focus: Vector3) -> float:
	var p := _place(key)
	var half := p.z * CELLS * 0.5
	return Vector2(p.x + half - focus.x, p.y + half - focus.z).length()


## The ground's heights changed over `area` (x, z; a dig): every tile over it is built again, the old one
## staying up until its new one arrives.
func reshape(area: Rect2) -> void:
	for key: Vector3i in _tiles.keys() + _pending.keys():
		var p := _place(key)
		if not Rect2(p.x, p.y, p.z * CELLS, p.z * CELLS).grow(p.z).intersects(area):
			continue
		if _pending.has(key):
			_redo[key] = true
		else:
			_pending[key] = true
			_queue.append(key)
	_since_cover = INF


## Whether the finest tile under a point is built, so there is ground to collide with.
func has_collision_at(x: float, z: float) -> bool:
	var size := ROOT_SIZE / float(1 << MAX_DEPTH)
	var key := Vector3i(MAX_DEPTH, floori((x + ROOT_SIZE * 0.5) / size), floori((z + ROOT_SIZE * 0.5) / size))
	return _tiles.has(key)


## Mark the tiles covering this node as shown; false if nothing built covers it yet.
func _cover(key: Vector3i, focus: Vector3, shown: Dictionary) -> bool:
	var p := _place(key)
	var size := p.z * CELLS
	var nearest := Vector2(clampf(0.0, p.x, p.x + size), clampf(0.0, p.y, p.y + size))
	if nearest.length() > TerrainGen.RADIUS + EDGE_MARGIN:
		return true
	if key.x < MAX_DEPTH and _distance(key, focus) < size * SPLIT:
		var kids := {}
		var all := true
		for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			if not _cover(Vector3i(key.x + 1, key.y * 2 + d.x, key.z * 2 + d.y), focus, kids):
				all = false
		if all:
			shown.merge(kids)
			return true
	if _tiles.has(key):
		shown[key] = true
		return true
	if not _pending.has(key):
		_pending[key] = true
		_queue.append(key)
	return false


## Heights on the tile's grid with a one-cell border (for normals), region tints, and the normals.
func _sample(key: Vector3i) -> Dictionary:
	var p := _place(key)
	var step := p.z
	var w := N + 2
	var heights := PackedFloat32Array()
	heights.resize(w * w)
	for j in w:
		for i in w:
			heights[j * w + i] = gen.height(p.x + (i - 1) * step, p.y + (j - 1) * step)
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	normals.resize(N * N)
	colors.resize(N * N)
	for j in N:
		for i in N:
			var c := (j + 1) * w + (i + 1)
			normals[j * N + i] = Vector3(heights[c - 1] - heights[c + 1], 2.0 * step, heights[c - w] - heights[c + w]).normalized()
			colors[j * N + i] = REGION_TINT[gen.region(p.x + i * step, p.y + j * step)]
	return {"heights": heights, "normals": normals, "colors": colors}


const REGION_TINT: Array[Color] = [
	Color(0.42, 0.40, 0.42), # basalt
	Color(0.55, 0.50, 0.46), # craters
	Color(0.78, 0.82, 0.88), # ice
	Color(0.70, 0.60, 0.36), # dunes
	Color(0.58, 0.38, 0.30), # canyons
]


func _add_tile(key: Vector3i, data: Dictionary) -> void:
	var p := _place(key)
	var step := p.z
	var w := N + 2
	var heights: PackedFloat32Array = data.heights
	var normals: PackedVector3Array = data.normals
	var colors: PackedColorArray = data.colors
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	for j in N:
		for i in N:
			verts.append(Vector3(p.x + i * step, heights[(j + 1) * w + i + 1], p.y + j * step))
	norms.append_array(normals)
	cols.append_array(colors)
	# The skirt: the rim again, dropped further than neighbouring levels can differ.
	var rim := _rim()
	var drop := step * 4.0
	for r in rim:
		verts.append(verts[r] - Vector3(0, drop, 0))
		norms.append(normals[r])
		cols.append(colors[r])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = _indices()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	# Only the finest ground casts shadows: coarser tiles cost more than the rest of the frame, and their
	# skirts would throw long straight shadows across the fine ground at a low sun.
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key.x == MAX_DEPTH else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visible = false
	add_child(instance)
	var tile := {"mesh": instance, "seen": _clock}
	if key.x == MAX_DEPTH:
		tile.body = _collision(p, heights)
	_tiles[key] = tile


## Collision for a finest tile: a height field over its grid.
func _collision(p: Vector3, heights: PackedFloat32Array) -> StaticBody3D:
	var w := N + 2
	var data := PackedFloat32Array()
	data.resize(N * N)
	for j in N:
		for i in N:
			data[j * N + i] = heights[(j + 1) * w + i + 1]
	var shape := HeightMapShape3D.new()
	shape.map_width = N
	shape.map_depth = N
	shape.map_data = data
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	var half := p.z * CELLS * 0.5
	body.position = Vector3(p.x + half, 0, p.y + half)
	body.scale = Vector3(p.z, 1, p.z)
	add_child(body)
	return body


func _free(key: Vector3i) -> void:
	var tile: Dictionary = _tiles[key]
	(tile.mesh as Node).queue_free()
	if tile.has("body"):
		(tile.body as Node).queue_free()
	_tiles.erase(key)


static var _index_cache := PackedInt32Array()
static var _rim_cache := PackedInt32Array()


## Grid vertex indices around the rim, in order.
static func _rim() -> PackedInt32Array:
	if not _rim_cache.is_empty():
		return _rim_cache
	for i in CELLS:
		_rim_cache.append(i)
	for j in CELLS:
		_rim_cache.append(j * N + CELLS)
	for i in range(CELLS, 0, -1):
		_rim_cache.append(CELLS * N + i)
	for j in range(CELLS, 0, -1):
		_rim_cache.append(j * N)
	return _rim_cache


## Triangles of the grid and its skirt, shared by every tile.
static func _indices() -> PackedInt32Array:
	if not _index_cache.is_empty():
		return _index_cache
	for j in CELLS:
		for i in CELLS:
			var a := j * N + i
			_index_cache.append_array([a, a + 1, a + N, a + 1, a + N + 1, a + N])
	var rim := _rim()
	var base := N * N
	for k in rim.size():
		var a := rim[k]
		var b := rim[(k + 1) % rim.size()]
		var a2 := base + k
		var b2 := base + (k + 1) % rim.size()
		# Both windings, so the skirt shows from either side.
		_index_cache.append_array([a, b, a2, b, b2, a2, a, a2, b, b, a2, b2])
	return _index_cache

## The ground's material for `body`, its noise seeded from `world_seed`: Cinder's split by glowing fissures,
## Rime's glittering with frost. Shared by the game and the title screen's backdrop.
static func ground_material(world_seed: int, body: String) -> ShaderMaterial:
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://game/terrain/terrain.gdshader")
	ground.set_shader_parameter("grain", _noise_texture(world_seed + 1, 0.02, false))
	ground.set_shader_parameter("grit", _noise_texture(world_seed + 2, 0.09, true))
	ground.set_shader_parameter("palette", SolarSystem.BODIES[body].palette)
	ground.set_shader_parameter("lava", 1.0 if SolarSystem.BODIES[body].get("ground", "") == "lava" else 0.0)
	ground.set_shader_parameter("frost", 1.0 if SolarSystem.BODIES[body].get("ground", "") == "frost" else 0.0)
	ground.set_shader_parameter("spore", 1.0 if SolarSystem.BODIES[body].get("ground", "") == "spore" else 0.0)
	ground.set_shader_parameter("shard", 1.0 if SolarSystem.BODIES[body].get("ground", "") == "shard" else 0.0)
	return ground


## Our own ground textures, generated from noise at load: seamless, mipmapped.
static func _noise_texture(noise_seed: int, frequency: float, colored: bool) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = frequency
	noise.fractal_octaves = 5
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.generate_mipmaps = true
	tex.noise = noise
	if colored:
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.55, 0.5, 0.48))
		ramp.set_color(1, Color(0.95, 0.9, 0.85))
		tex.color_ramp = ramp
	return tex
