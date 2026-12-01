## The resource nodes around the player, streamed by cell: boulders, ore deposits, ice and crystals, each
## a body you can hit. Broken nodes are remembered (by id) and never come back.
class_name NodeField
extends Node3D

## Cells within this many metres of the player are loaded.
const LOAD_RADIUS := 150.0
## Physics layer of nodes, so tool swings hit only them.
const LAYER := 2

signal broken(kind: String, id: String, at: Vector3)

var gen: TerrainGen
## Ids of nodes already mined out.
var mined := {}
var _cells := {}
var _meshes := {}
var _hp := {}


func _init(terrain: TerrainGen, already_mined: Dictionary) -> void:
	gen = terrain
	mined = already_mined
	for kind: String in Nodes.KINDS:
		_meshes[kind] = NodeLook.mesh(kind)


func update_focus(focus: Vector3) -> void:
	var r := int(ceil(LOAD_RADIUS / Nodes.CELL))
	var fx := floori(focus.x / Nodes.CELL)
	var fz := floori(focus.z / Nodes.CELL)
	var wanted := {}
	for cx in range(fx - r, fx + r + 1):
		for cz in range(fz - r, fz + r + 1):
			if Vector2((cx + 0.5) * Nodes.CELL - focus.x, (cz + 0.5) * Nodes.CELL - focus.z).length() < LOAD_RADIUS:
				wanted[Vector2i(cx, cz)] = true
	for cell: Vector2i in _cells.keys():
		if not wanted.has(cell):
			for body: Node in _cells[cell]:
				body.queue_free()
			_cells.erase(cell)
	# A few new cells per frame, so walking never hitches.
	var added := 0
	for cell: Vector2i in wanted:
		if _cells.has(cell):
			continue
		_cells[cell] = _spawn_cell(cell)
		added += 1
		if added >= 4:
			break


func _spawn_cell(cell: Vector2i) -> Array[Node]:
	var bodies: Array[Node] = []
	for n: Dictionary in Nodes.in_cell(gen, cell.x, cell.y):
		if mined.has(n.id):
			continue
		var kind: String = n.kind
		var size: float = Nodes.KINDS[kind].size
		var body := StaticBody3D.new()
		body.collision_layer = LAYER | 1
		body.set_meta("node_id", n.id)
		body.set_meta("kind", kind)
		var mesh := MeshInstance3D.new()
		mesh.mesh = _meshes[kind]
		mesh.scale = Vector3.ONE * size
		body.add_child(mesh)
		var shape := SphereShape3D.new()
		shape.radius = size * 0.75
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position.y = size * 0.35
		body.add_child(col)
		# Sunk a little, so boulders sit in the ground rather than on it.
		body.position = Vector3(n.x, gen.height(n.x, n.z) - size * 0.15, n.z)
		body.rotation.y = n.yaw
		add_child(body)
		bodies.append(body)
	return bodies


## Where the nearest node still standing within `reach` of `at` is (v12 T1, the tutorial's marker);
## Vector3.INF when none is loaded that near.
func nearest(at: Vector3, reach: float) -> Vector3:
	var best := Vector3.INF
	var best_d := reach
	for cell: Vector2i in _cells:
		for body: Node in _cells[cell]:
			var b := body as Node3D
			if b == null or not is_instance_valid(b):
				continue
			var d := b.global_position.distance_to(at)
			if d < best_d:
				best_d = d
				best = b.global_position
	return best


## Someone else mined a node out: it's gone here too.
func remove_node(id: String) -> void:
	mined[id] = true
	for cell: Vector2i in _cells:
		for body: Node in (_cells[cell] as Array).duplicate():
			if body.get_meta("node_id") == id:
				(_cells[cell] as Array).erase(body)
				body.queue_free()


## A tool blow on a node body: wears it down, shakes it, and breaks it at zero.
func hit(body: StaticBody3D, damage: float) -> void:
	var id: String = body.get_meta("node_id")
	var kind: String = body.get_meta("kind")
	var hp: float = _hp.get(id, float(Nodes.KINDS[kind].hp)) - damage
	var mesh := body.get_child(0) as Node3D
	var tween := create_tween()
	tween.tween_property(mesh, "position", Vector3(randf_range(-0.08, 0.08), 0, randf_range(-0.08, 0.08)), 0.05)
	tween.tween_property(mesh, "position", Vector3.ZERO, 0.08)
	if hp > 0.0:
		_hp[id] = hp
		return
	_hp.erase(id)
	mined[id] = true
	for cell: Vector2i in _cells:
		(_cells[cell] as Array).erase(body)
	broken.emit(kind, id, body.global_position)
	body.queue_free()
