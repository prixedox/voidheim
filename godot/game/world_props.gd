## Each world's own ground scatter (v12, world looks): Outhold's basalt columns, Cinder's obsidian spires and
## lava vents, Rime's ice blades and snowdrifts, Verdance's glowing caps and coral fungus, the Belt's crystal
## splays and, overhead, drifting rock and Holder hull plates. Built square by square round the player from
## art/props.glb (tools/blender/props.py), one multimesh per kind a square, and dropped again behind; only
## the tall kinds get collision. Late in Outhold's terraforming, butterflies drift over the flowers by day.
## Placement is pure (WorldProps.spots) so every co-op copy agrees.
class_name WorldProps
extends Node3D

const PATCH := 48.0
## Squares are built out to this far (m), and fewer of them on the low setting.
const DRAW := 260.0
const DRAW_LOW := 150.0
const BUILDS_PER_FRAME := 1

## body -> [{mesh, count (per square, before the slope and clear checks), size [min, max], sink (m),
## tilt (radians at most), solid (collision radius at unit size, 0 for none), air (height above ground
## [min, max], for drifting pieces)}]
const KINDS := {
	"outhold": [
		{"mesh": "basalt_stack", "count": 3, "size": [0.8, 2.2], "sink": 0.15, "tilt": 0.12, "solid": 0.45},
	],
	"cinder": [
		{"mesh": "obsidian_spire", "count": 4, "size": [0.8, 2.6], "sink": 0.1, "tilt": 0.2, "solid": 0.35},
		{"mesh": "lava_vent", "count": 2, "size": [1.2, 3.0], "sink": 0.05, "tilt": 0.05, "solid": 0.0},
	],
	"rime": [
		{"mesh": "ice_spike", "count": 4, "size": [0.7, 2.0], "sink": 0.1, "tilt": 0.15, "solid": 0.25},
		{"mesh": "snowdrift", "count": 6, "size": [1.5, 4.0], "sink": 0.05, "tilt": 0.02, "solid": 0.0},
	],
	"verdance": [
		{"mesh": "glow_caps", "count": 7, "size": [0.8, 2.2], "sink": 0.05, "tilt": 0.1, "solid": 0.0},
		{"mesh": "coral_fungus", "count": 5, "size": [0.9, 2.4], "sink": 0.05, "tilt": 0.15, "solid": 0.0},
	],
	"shard_belt": [
		{"mesh": "shard_crystal", "count": 4, "size": [0.7, 2.2], "sink": 0.1, "tilt": 0.25, "solid": 0.3},
		{"mesh": "debris_rock", "count": 4, "size": [1.0, 4.5], "sink": 0.0, "tilt": PI, "solid": 0.0, "air": [10.0, 45.0]},
		{"mesh": "debris_plate", "count": 1, "size": [1.5, 3.5], "sink": 0.0, "tilt": PI, "solid": 0.0, "air": [12.0, 40.0]},
	],
}

static var _meshes := {}

var body := "outhold"
var draw := DRAW
var _gen: TerrainGen
var _clear: Array[Vector3]
var _built := {}
var _queue: Array[Vector2i] = []
var _last_focus := Vector3(INF, 0, 0)
## The drifting pieces of each square, turned slowly in _process.
var _drifters: Array[Node3D] = []
var _butterflies: GPUParticles3D = null


func _init(gen: TerrainGen, keep_clear: Array[Vector3], world := "outhold") -> void:
	_gen = gen
	_clear = keep_clear
	body = world
	if _meshes.is_empty():
		var scene := (load("res://art/props.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(mi.name)] = mi.mesh
		scene.free()


## Where kind `k` (an entry of KINDS[body]) stands in square `sq`: [Transform3D], seeded by the world and
## the square, off steep slopes, out of caves and away from `keep_clear` ([x, z, radius]).
static func spots(gen: TerrainGen, world: String, sq: Vector2i, k: int, keep_clear: Array[Vector3]) -> Array[Transform3D]:
	var kind: Dictionary = KINDS[world][k]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.world_seed, sq.x, sq.y, k, "props"])
	var out: Array[Transform3D] = []
	var lo := Vector2(sq.x * PATCH, sq.y * PATCH)
	var caves := RegionFeatures.caves_near(gen, lo, lo + Vector2(PATCH, PATCH))
	var air: Array = kind.get("air", [])
	for i in int(kind.count):
		var x := lo.x + rng.randf() * PATCH
		var z := lo.y + rng.randf() * PATCH
		var size := rng.randf_range(float(kind.size[0]), float(kind.size[1]))
		var yaw := rng.randf() * TAU
		var tilt := rng.randf_range(-float(kind.tilt), float(kind.tilt))
		var lift := rng.randf_range(float(air[0]), float(air[1])) if not air.is_empty() else 0.0
		if air.is_empty() and gen.normal(x, z).y < 0.8:
			continue
		if not caves.is_empty() and RegionFeatures.in_cave(caves, x, z):
			continue
		var blocked := false
		for c in keep_clear:
			if Vector2(x - c.x, z - c.y).length() < c.z + size:
				blocked = true
				break
		if blocked:
			continue
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
		out.append(Transform3D(b.scaled(Vector3.ONE * size), Vector3(x, gen.height(x, z) - float(kind.sink) * size + lift, z)))
	return out


## Build the missing squares within `draw` of `focus`, nearest first, a few a frame, and drop those behind.
func update_focus(focus: Vector3) -> void:
	if not KINDS.has(body):
		return
	if focus.distance_to(_last_focus) > 6.0:
		_last_focus = focus
		var reach := ceili(draw / PATCH)
		var at := Vector2i(floori(focus.x / PATCH), floori(focus.z / PATCH))
		var wanted := {}
		for i in range(-reach, reach + 1):
			for j in range(-reach, reach + 1):
				var sq := at + Vector2i(i, j)
				var mid := Vector2((sq.x + 0.5) * PATCH, (sq.y + 0.5) * PATCH)
				if mid.distance_to(Vector2(focus.x, focus.z)) < draw:
					wanted[sq] = true
		for sq: Vector2i in _built.keys():
			if not wanted.has(sq):
				var node := _built[sq] as Node3D
				_drifters.erase(node.get_node_or_null("drift"))
				node.queue_free()
				_built.erase(sq)
		_queue.clear()
		for sq: Vector2i in wanted:
			if not _built.has(sq):
				_queue.append(sq)
		var here := Vector2(focus.x, focus.z) / PATCH
		_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (Vector2(a) - here).length_squared() < (Vector2(b) - here).length_squared())
	for n in BUILDS_PER_FRAME:
		if _queue.is_empty():
			break
		var sq: Vector2i = _queue.pop_front()
		_built[sq] = _build(sq)


func _build(sq: Vector2i) -> Node3D:
	var holder := Node3D.new()
	add_child(holder)
	var solid := StaticBody3D.new()
	var drift: Node3D = null
	var kinds: Array = KINDS[body]
	for k in kinds.size():
		var kind: Dictionary = kinds[k]
		if not _meshes.has(kind.mesh):
			continue
		var at := spots(_gen, body, sq, k, _clear)
		if at.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _meshes[kind.mesh]
		mm.instance_count = at.size()
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if float(kind.solid) > 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.visibility_range_end = draw + PATCH
		if kind.has("air"):
			# Drifting pieces turn slowly about the square's middle, so the sky over the Belt moves.
			if drift == null:
				drift = Node3D.new()
				drift.name = "drift"
				drift.position = Vector3((sq.x + 0.5) * PATCH, 0, (sq.y + 0.5) * PATCH)
				holder.add_child(drift)
				_drifters.append(drift)
			for i in at.size():
				mm.set_instance_transform(i, Transform3D(at[i].basis, at[i].origin - drift.position))
			drift.add_child(inst)
			continue
		for i in at.size():
			mm.set_instance_transform(i, at[i])
			if float(kind.solid) > 0.0:
				var s := at[i].basis.get_scale().x
				var shape := CylinderShape3D.new()
				shape.radius = float(kind.solid) * s
				shape.height = 1.6 * s
				var col := CollisionShape3D.new()
				col.shape = shape
				col.position = at[i].origin + Vector3(0, shape.height / 2, 0)
				solid.add_child(col)
		holder.add_child(inst)
	if solid.get_child_count() > 0:
		holder.add_child(solid)
	else:
		solid.free()
	return holder


func _process(delta: float) -> void:
	# v12 T2: squares dropped behind free their drifters; the list sheds them instead of growing forever.
	var gone := false
	for d in _drifters:
		if is_instance_valid(d):
			d.rotate_y(delta * 0.01)
		else:
			gone = true
	if gone:
		_drifters = _drifters.filter(func(d: Variant) -> bool: return is_instance_valid(d))
	if _butterflies != null and _butterflies.emitting:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_butterflies.global_position = cam.global_position + Vector3(0, -0.5, 0)


## Butterflies over the flowers: on from Flowers on Outhold (or any world terraformed that far), by day only.
func set_life(flowers_open: bool, daylight: float) -> void:
	var want := flowers_open and daylight > 0.35
	if want and _butterflies == null:
		_butterflies = _butterfly_swarm()
		add_child(_butterflies)
	if _butterflies != null:
		_butterflies.emitting = want


static func _butterfly_swarm() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 40
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.visibility_aabb = AABB(Vector3(-30, -6, -30), Vector3(60, 14, 60))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(22, 1.5, 22)
	m.direction = Vector3(1, 0.2, 0)
	m.spread = 180.0
	m.initial_velocity_min = 0.4
	m.initial_velocity_max = 1.1
	m.gravity = Vector3.ZERO
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 2.5
	m.turbulence_noise_scale = 3.0
	m.turbulence_influence_min = 0.15
	m.turbulence_influence_max = 0.35
	# Wings beating: the quad's size flickers through its life.
	var beat := Curve.new()
	for i in 25:
		beat.add_point(Vector2(i / 24.0, 1.0 if i % 2 == 0 else 0.25))
	var tex := CurveTexture.new()
	tex.curve = beat
	m.scale_curve = tex
	var colours := Gradient.new()
	colours.set_color(0, Color(1.0, 0.75, 0.1))
	colours.set_color(1, Color(0.95, 0.3, 0.55))
	colours.add_point(0.5, Color(0.55, 0.75, 1.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = colours
	m.color_initial_ramp = ramp
	p.process_material = m
	var quad := QuadMesh.new()
	quad.size = Vector2(0.18, 0.12)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	p.draw_pass_1 = quad
	return p


## Build every square round `focus` now (for capture shots).
func build_all(focus: Vector3) -> void:
	_last_focus = Vector3(INF, 0, 0)
	update_focus(focus)
	while not _queue.is_empty():
		var sq: Vector2i = _queue.pop_front()
		_built[sq] = _build(sq)
