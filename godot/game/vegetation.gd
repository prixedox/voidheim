## Plants around you, where the ground is alive (see Flora): swaying grass and shrubs near, trees further.
## Built per 24 m patch as multimeshes, and rebuilt when a patch's life changes enough to show.
class_name Vegetation
extends Node3D

const PATCH := 24.0
## Set from the graphics preset.
var grass_radius := 60.0
var tree_radius := 140.0
var grass_share := 0.7
## Candidate spots per patch side for grass, shrubs and trees.
const GRASS_GRID := 22
const SHRUB_GRID := 3
const TREE_GRID := 3
## Patches rebuilt per frame at most.
const BUILDS_PER_FRAME := 2

var gen: TerrainGen
## {Vector2i: {node, sig}}
var _patches := {}
var _grass_mesh: Mesh
var _shrub_mesh: Mesh
var _tree_mesh: Mesh
var _broad_mesh: Mesh
var _pebble_mesh: Mesh
## Loose stones near you, on every ground living or dead: candidates per patch side.
const PEBBLE_GRID := 12
const PEBBLE_RADIUS := 32.0
var _focus := Vector2.ZERO
var _stone_mat: StandardMaterial3D = null
## The ground's cast on this world, for the stones lying on it.
var stone_color := Color(0.42, 0.4, 0.4)
var _sources: Array = []
## Patches waiting to be built: [[patch, near, signature]], nearest first.
var _queue: Array[Array] = []
var _values := {}


func _init(terrain: TerrainGen) -> void:
	gen = terrain
	_grass_mesh = _blades()
	_shrub_mesh = _shrub()
	_tree_mesh = _tree()
	_broad_mesh = _broadleaf()
	_pebble_mesh = _pebble()


## Work out which patches are wanted around `focus` and which need building (once a second is enough);
## build_some() then builds them a few per frame, nearest first.
func update_focus(focus: Vector3, sources: Array, values: Dictionary) -> void:
	_sources = sources
	_values = values
	_focus = Vector2(focus.x, focus.z)
	var r := int(ceil(tree_radius / PATCH))
	var fx := floori(focus.x / PATCH)
	var fz := floori(focus.z / PATCH)
	var wanted := {}
	for px in range(fx - r, fx + r + 1):
		for pz in range(fz - r, fz + r + 1):
			var d := Vector2((px + 0.5) * PATCH - focus.x, (pz + 0.5) * PATCH - focus.z).length()
			if d < tree_radius:
				wanted[Vector2i(px, pz)] = d < grass_radius
	for p: Vector2i in _patches.keys():
		if not wanted.has(p):
			(_patches[p].node as Node).queue_free()
			_patches.erase(p)
	_queue.clear()
	for p: Vector2i in wanted:
		var sig := _signature(p, wanted[p])
		if not _patches.has(p) or _patches[p].sig != sig:
			_queue.append([p, wanted[p], sig])
	var centre := Vector2(focus.x, focus.z) / PATCH
	_queue.sort_custom(func(a: Array, b: Array) -> bool: return (Vector2(a[0]) - centre).length_squared() < (Vector2(b[0]) - centre).length_squared())


## Build the next few queued patches (call every frame).
func build_some() -> void:
	for i in BUILDS_PER_FRAME:
		if _queue.is_empty():
			return
		var job: Array = _queue.pop_front()
		var p: Vector2i = job[0]
		if _patches.has(p):
			(_patches[p].node as Node).queue_free()
		_patches[p] = {"node": _build(p, job[1]), "sig": job[2]}


## What a patch would show, coarsely: rebuilt only when this changes.
func _signature(p: Vector2i, near: bool) -> String:
	var parts: PackedStringArray = [str(near), str(grass_share), str(_stones_near(p))]
	for layer: String in Flora.LAYERS:
		parts.append("1" if Flora.layer_open(layer, _values) else "0")
	for corner: Vector2 in [Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.2, 0.8), Vector2(0.8, 0.8), Vector2(0.5, 0.5)]:
		parts.append(str(snappedf(Flora.life_at((p.x + corner.x) * PATCH, (p.y + corner.y) * PATCH, _sources, _values), 0.1)))
	return ",".join(parts)


func _build(p: Vector2i, near: bool) -> Node3D:
	var holder := Node3D.new()
	add_child(holder)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.world_seed, p.x, p.y])
	if _stones_near(p):
		holder.add_child(_pebbles(p, rng))
	if near and Flora.layer_open("grass", _values):
		holder.add_child(_scatter(p, roundi(GRASS_GRID * sqrt(grass_share)), _grass_mesh, rng, 0.75, Vector2(0.7, 1.3), 0.15))
	if near and Flora.layer_open("shrubs", _values):
		holder.add_child(_scatter(p, SHRUB_GRID, _shrub_mesh, rng, 1.05, Vector2(0.5, 1.1), 0.1))
	if Flora.layer_open("trees", _values):
		# Two kinds: tall layered conifers, and fewer broad round-crowned trees among them.
		var body := StaticBody3D.new()
		for kind: Array in [[_tree_mesh, TREE_GRID, 0.9], [_broad_mesh, TREE_GRID - 1, 1.0]]:
			var trees := _scatter(p, kind[1], kind[0], rng, kind[2], Vector2(0.8, 1.5), 0.0)
			trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			holder.add_child(trees)
			# Trunks you can't walk through, and that the camera keeps in front of.
			var mm := trees.multimesh
			for k in mm.instance_count:
				var t := mm.get_instance_transform(k)
				var shape := CylinderShape3D.new()
				shape.radius = 0.35 * t.basis.get_scale().x
				shape.height = 6.0 * t.basis.get_scale().y
				var col := CollisionShape3D.new()
				col.shape = shape
				col.position = t.origin + Vector3(0, shape.height / 2, 0)
				body.add_child(col)
		holder.add_child(body)
	return holder


## Stones only close by: further out they're too small to see but still cost frames.
func _stones_near(p: Vector2i) -> bool:
	return Vector2((p.x + 0.5) * PATCH - _focus.x, (p.y + 0.5) * PATCH - _focus.y).length() < PEBBLE_RADIUS


## Stones strewn over the patch: most small, a few fist-sized, half sunk, at any turn; not on steep slopes.
func _pebbles(p: Vector2i, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	var spots: Array[Transform3D] = []
	var cell := PATCH / PEBBLE_GRID
	for i in PEBBLE_GRID:
		for j in PEBBLE_GRID:
			if rng.randf() < 0.25:
				continue
			var x := (p.x * PATCH) + (i + rng.randf()) * cell
			var z := (p.y * PATCH) + (j + rng.randf()) * cell
			if gen.normal(x, z).y < 0.8:
				continue
			var size := 0.1 + pow(rng.randf(), 2.5) * 0.55
			var b := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4)))
			b = b.scaled(Vector3(size * rng.randf_range(0.8, 1.4), size * rng.randf_range(0.5, 0.9), size))
			spots.append(Transform3D(b, Vector3(x, gen.height(x, z) - size * 0.25, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _pebble_mesh
	mm.instance_count = spots.size()
	for k in spots.size():
		mm.set_instance_transform(k, spots[k])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	# A plain material: at this size the facets do the work and a patterned shader only costs frames.
	if _stone_mat == null:
		_stone_mat = StandardMaterial3D.new()
		_stone_mat.albedo_color = stone_color
		_stone_mat.roughness = 0.9
	inst.material_override = _stone_mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return inst


## A unit pebble: a sphere knocked out of round, flat-shaded.
static func _pebble() -> Mesh:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 7
	sphere.rings = 4
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 2.0
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for idx: int in arrays[Mesh.ARRAY_INDEX]:
		var v := verts[idx]
		st.add_vertex(v * (1.0 + noise.get_noise_3dv(v) * 0.35))
	st.generate_normals()
	return st.commit()


## Plants on a jittered grid over the patch, kept where life (plus a little noise) clears `threshold`,
## sunk `sink` metres into the ground, at random turns and sizes; never on steep slopes or under water.
func _scatter(p: Vector2i, grid: int, mesh: Mesh, rng: RandomNumberGenerator, threshold: float, sizes: Vector2, sink: float) -> MultiMeshInstance3D:
	var spots: Array[Transform3D] = []
	var cell := PATCH / grid
	for i in grid:
		for j in grid:
			var x := (p.x * PATCH) + (i + rng.randf()) * cell
			var z := (p.y * PATCH) + (j + rng.randf()) * cell
			var keep := rng.randf()
			var life := Flora.life_at(x, z, _sources, _values)
			if life + keep * 0.35 < threshold + 0.1:
				continue
			if gen.normal(x, z).y < 0.85:
				continue
			var y := gen.height(x, z)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(sizes.x, sizes.y) * (0.6 + 0.4 * life))
			spots.append(Transform3D(b, Vector3(x, y - sink, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for k in spots.size():
		mm.set_instance_transform(k, spots[k])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return inst


static var _sway: ShaderMaterial = null


## One material for every plant: vertex colours, and a sway that grows toward the tips (by height).
static func _material() -> ShaderMaterial:
	if _sway == null:
		_sway = ShaderMaterial.new()
		_sway.shader = preload("res://game/plants.gdshader")
	return _sway


## A clump of seven bent blades, dark at the root and bright at the tip.
static func _blades() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for b in 16:
		var a := rng.randf() * TAU
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.1, 0.35)
		var h := rng.randf_range(0.25, 0.75)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.07
		var base := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.3)
		var root := Color(0.12, 0.22, 0.08)
		var tip := Color(0.45, 0.7, 0.25)
		for tri: Array in [[base - side, root], [base + side, root], [base + lean + Vector3(0, h, 0), tip]]:
			st.set_color(tri[1])
			st.add_vertex(tri[0])
	st.generate_normals()
	st.set_material(_material())
	return st.commit()


## A fan shrub: broad pointed leaves arching out of the ground, dark inside, pale at the tips.
static func _shrub() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * 0.13
		var len := rng.randf_range(0.7, 1.1)
		var mid := out * len * 0.45 + Vector3(0, len * 0.75, 0)
		var tip := out * len + Vector3(0, len * 0.55, 0)
		var dark := Color(0.1, 0.22, 0.1)
		var light := Color(0.35, 0.55, 0.22)
		for tri: Array in [[Vector3.ZERO, dark], [mid - side, light.darkened(0.3)], [mid + side, light.darkened(0.3)], [mid - side, light.darkened(0.3)], [tip, light], [mid + side, light.darkened(0.3)]]:
			st.set_color(tri[1])
			st.add_vertex(tri[0])
	st.generate_normals()
	st.set_material(_material())
	return st.commit()


## An alien tree: a leaning, tapering trunk and a few stacked flattened canopies.
## A conifer: a tapered trunk under tiers of drooping cones, narrowing to a point.
static func _tree() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.08
	trunk.bottom_radius = 0.4
	trunk.height = 7.5
	trunk.radial_segments = 7
	trunk.rings = 3
	_append(st, trunk, Transform3D(Basis(), Vector3(0, 3.75, 0)), Color(0.22, 0.15, 0.12), Color(0.36, 0.26, 0.2))
	for k in 5:
		var tier := CylinderMesh.new()
		tier.top_radius = 0.05
		tier.bottom_radius = 2.3 - k * 0.38
		tier.height = 2.3 - k * 0.18
		tier.radial_segments = 8
		tier.rings = 1
		var turn := Basis(Vector3.UP, k * 0.7)
		_append(st, tier, Transform3D(turn, Vector3(0, 2.6 + k * 1.15, 0)), Color(0.06, 0.2, 0.12), Color(0.2, 0.42, 0.22))
	st.generate_normals()
	st.set_material(_material())
	return st.commit()


## A broadleaf: a leaning trunk forking into a crown of a few round leaf clusters.
static func _broadleaf() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16
	trunk.bottom_radius = 0.42
	trunk.height = 5.0
	trunk.radial_segments = 7
	trunk.rings = 3
	_append(st, trunk, Transform3D(Basis(Vector3.FORWARD, 0.06), Vector3(0.1, 2.5, 0)), Color(0.26, 0.18, 0.13), Color(0.38, 0.28, 0.2))
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for k in 6:
		var a := TAU * k / 6.0 + rng.randf_range(-0.3, 0.3)
		var r := 1.0 if k > 0 else 0.0
		var ball := SphereMesh.new()
		ball.radius = rng.randf_range(1.2, 1.7)
		ball.height = ball.radius * 1.5
		ball.radial_segments = 8
		ball.rings = 4
		var at := Vector3(cos(a) * r * 1.4, 5.3 + rng.randf_range(-0.4, 0.8) + (1.0 if k == 0 else 0.0), sin(a) * r * 1.4)
		_append(st, ball, Transform3D(Basis(), at), Color(0.1, 0.24, 0.1), Color(0.34, 0.5, 0.18))
	st.generate_normals()
	st.set_material(_material())
	return st.commit()


static func _append(st: SurfaceTool, mesh: PrimitiveMesh, t: Transform3D, low: Color, high: Color) -> void:
	var arrays := mesh.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var lo := INF
	var hi := -INF
	for v in verts:
		lo = minf(lo, v.y)
		hi = maxf(hi, v.y)
	for idx: int in arrays[Mesh.ARRAY_INDEX]:
		var v := verts[idx]
		st.set_color(low.lerp(high, (v.y - lo) / maxf(0.001, hi - lo)))
		st.add_vertex(t * v)
