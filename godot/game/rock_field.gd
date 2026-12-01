## Boulder fields and cliff rock (see RockFields), built square by square round the player and dropped
## again behind. A square's stones (art/rocks.glb's boulder, tools/blender/rocks.py) are one multimesh, for
## the frame time, and only its big stones get collision (a sphere, as resource nodes have); its cliff rock
## is one mesh, sampled on a worker thread like the ground's tiles. The ground's own collision lies under
## the rock.
class_name RockField
extends Node3D

## Squares are built out to this far (m); cliff rock shows that far, stones a little less.
const DRAW := 600.0
const STONE_DRAW := 450.0
## Squares built per frame at most, nearest first, so streaming never stalls a frame.
const BUILDS_PER_FRAME := 2

static var _meshes := {}

var _gen: TerrainGen
var _clear: Array[Vector3]
var _stone: Material
var _built := {}
var _done_mutex := Mutex.new()
var _done: Array[Dictionary] = []
var _task_ids: Array[int] = []
var _drain_once := false
## Where the squares were last looked over, and whether some were left to build then.
var _last_focus := Vector3(INF, 0, 0)
var _behind := false


func _init(gen: TerrainGen, keep_clear: Array[Vector3], tint: Color) -> void:
	_gen = gen
	_clear = keep_clear
	_stone = Surface.material(Surface.Pattern.ROCK, (Color(0.42, 0.39, 0.37) * tint).clamp(), 0.9, 0.0, 1.5)
	if _meshes.is_empty():
		var scene := (load("res://art/rocks.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(mi.name)] = mi.mesh
		scene.free()
	assert(_meshes.has("boulder"), "rocks.glb has no boulder (has %s)" % [_meshes.keys()])


## Build the missing squares within DRAW of `focus`, nearest first, and drop those well past it.
func update_focus(focus: Vector3) -> void:
	# v12 T2: nothing copied or filtered on the frames no cliff job is out (most of them).
	# A job that finished after this frame's look is drained the frame after (_drain_once).
	var arrived: Array = []
	if not _task_ids.is_empty() or _drain_once:
		_drain_once = not _task_ids.is_empty()
		_done_mutex.lock()
		arrived = _done.duplicate()
		_done.clear()
		_done_mutex.unlock()
		_task_ids = _task_ids.filter(func(id: int) -> bool: return not WorkerThreadPool.is_task_completed(id))
	for job: Dictionary in arrived:
		if _built.has(job.sq) and not (job.data as Dictionary).is_empty():
			(_built[job.sq] as Node).add_child(_cliff(job.data))
	# Looking over every square is the costly part: only once you've moved a little, or to catch up.
	if not _behind and focus.distance_to(_last_focus) < 4.0:
		return
	_last_focus = focus
	var here := Vector2(focus.x, focus.z)
	var reach := ceili(DRAW / RockFields.SQUARE)
	var at := RockFields.square_of(focus.x, focus.z)
	var missing: Array[Vector2i] = []
	for i in range(-reach, reach + 1):
		for j in range(-reach, reach + 1):
			var sq := at + Vector2i(i, j)
			if not _built.has(sq) and _centre(sq).distance_to(here) < DRAW:
				missing.append(sq)
	missing.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _centre(a).distance_to(here) < _centre(b).distance_to(here))
	for sq: Vector2i in missing.slice(0, BUILDS_PER_FRAME):
		_built[sq] = _build(sq)
	_behind = missing.size() > BUILDS_PER_FRAME
	for sq: Vector2i in _built.keys():
		if _centre(sq).distance_to(here) > DRAW + RockFields.SQUARE * 1.5:
			(_built[sq] as Node).queue_free()
			_built.erase(sq)


## How many squares stand built; read by checks.
func built() -> int:
	return _built.size()


## Whether square `sq` stands built; read by checks.
func has_square(sq: Vector2i) -> bool:
	return _built.has(sq)


## The stone transforms standing in square `sq`, and its cliff rock's mesh (null for none yet); read by checks.
func square_contents(sq: Vector2i) -> Array:
	var node: Node3D = _built.get(sq)
	var stones: Array[Transform3D] = []
	if node == null:
		return [stones, null]
	var mmi := node.get_node_or_null("Stones") as MultiMeshInstance3D
	if mmi != null:
		for k in mmi.multimesh.instance_count:
			stones.append(mmi.multimesh.get_instance_transform(k))
	var rock := node.get_node_or_null("Cliff") as MeshInstance3D
	return [stones, rock.mesh if rock != null else null]


## Jobs still running hold this field's generator; they finish before it goes.
func _exit_tree() -> void:
	for id in _task_ids:
		WorkerThreadPool.wait_for_task_completion(id)
	_task_ids.clear()


func _centre(sq: Vector2i) -> Vector2:
	return (Vector2(sq) + Vector2(0.5, 0.5)) * RockFields.SQUARE


func _build(sq: Vector2i) -> Node3D:
	var node := Node3D.new()
	node.name = "Square%d_%d" % [sq.x, sq.y]
	add_child(node)
	var stones: Array[Transform3D] = []
	for b: Dictionary in RockFields.boulders(_gen, sq, _clear):
		var size: float = b.size
		# Sunk to the lowest ground under it, and a little more, so it never floats on a slope.
		var ground := _gen.height(b.x, b.z)
		for k in 4:
			var p := Vector2(b.x, b.z) + Vector2.from_angle(TAU * k / 4.0) * size * 0.5
			ground = minf(ground, _gen.height(p.x, p.y))
		var basis := Basis(Vector3.UP, b.yaw) * Basis(Vector3.RIGHT, b.tilt) * Basis.from_scale(b.stretch * size)
		var at := Vector3(b.x, ground - size * 0.15, b.z)
		stones.append(Transform3D(basis, at))
		if size >= RockFields.BIG:
			node.add_child(_stone_body(at, size * (b.stretch as Vector3).y))
	if not stones.is_empty():
		node.add_child(_multimesh("Stones", _meshes.boulder, stones, STONE_DRAW))
	_task_ids.append(WorkerThreadPool.add_task(_cliff_job.bind(sq)))
	return node


func _cliff_job(sq: Vector2i) -> void:
	var cells := RockFields.cliff_cells(_gen, sq)
	var data := {} if cells.is_empty() else RockFields.cliff_mesh(_gen, cells)
	_done_mutex.lock()
	_done.append({"sq": sq, "data": data})
	_done_mutex.unlock()


func _cliff(data: Dictionary) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data.verts
	arrays[Mesh.ARRAY_NORMAL] = data.normals
	arrays[Mesh.ARRAY_COLOR] = data.colors
	arrays[Mesh.ARRAY_INDEX] = data.indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "Cliff"
	mi.mesh = mesh
	mi.material_override = _stone
	mi.visibility_range_end = DRAW
	return mi


func _multimesh(mesh_name: String, mesh: Mesh, transforms: Array[Transform3D], draw: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for k in transforms.size():
		mm.set_instance_transform(k, transforms[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = mesh_name
	mmi.multimesh = mm
	mmi.material_override = _stone
	mmi.visibility_range_end = draw
	return mmi


## A big stone's collision: the resource nodes' sphere (0.75 round, 0.35 up at unit size), scaled.
func _stone_body(at: Vector3, size: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at + Vector3(0, 0.35 * size, 0)
	var shape := SphereShape3D.new()
	shape.radius = 0.75 * size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	return body
