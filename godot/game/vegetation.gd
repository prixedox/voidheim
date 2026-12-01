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
## Flower clumps in three colours, scattered in the grass once the Flowers stage comes.
var _flower_meshes: Array[Mesh] = []
const FLOWER_GRID := 9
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
## This world's own growth (SolarSystem.native_life); a world that has it grows fungus, not trees.
var native := 0.0
## Trunk radii (m at unit scale) of the tall and the broad kind, for their colliders.
var _trunks := [0.35, 0.55]


func _init(terrain: TerrainGen, body := "outhold") -> void:
	gen = terrain
	var fungal := SolarSystem.native_life(body) > 0.0
	# Fungal worlds: violet moss in place of grass, giant mushrooms and glowing spore stalks in place of trees.
	_grass_mesh = _blades(Color(0.16, 0.1, 0.2), Color(0.55, 0.4, 0.7)) if fungal else _blades()
	_shrub_mesh = _shrub()
	_tree_mesh = _tree_model("giant_mushroom" if fungal else "conifer")
	_broad_mesh = _tree_model("spore_stalk" if fungal else "alien_tree")
	if fungal:
		_trunks = [0.7, 0.15]
	_pebble_mesh = _pebble()
	for petal: Color in [Color(0.85, 0.06, 0.1), Color(1.0, 0.7, 0.0), Color(0.45, 0.15, 0.9)]:
		_flower_meshes.append(_flowers(petal))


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
		parts.append(str(snappedf(Flora.life_at((p.x + corner.x) * PATCH, (p.y + corner.y) * PATCH, _sources, _values, native), 0.1)))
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
	if near and Flora.layer_open("flowers", _values):
		for mesh: Mesh in _flower_meshes:
			holder.add_child(_scatter(p, FLOWER_GRID, mesh, rng, 0.8, Vector2(0.7, 1.2), 0.05))
	if near and Flora.layer_open("shrubs", _values):
		holder.add_child(_scatter(p, SHRUB_GRID, _shrub_mesh, rng, 1.05, Vector2(0.5, 1.1), 0.1))
	if Flora.layer_open("trees", _values):
		# Two kinds: tall layered conifers, and fewer round-crowned alien trees among them, thicker in the trunk.
		var body := StaticBody3D.new()
		for kind: Array in [[_tree_mesh, TREE_GRID, 0.9, _trunks[0]], [_broad_mesh, TREE_GRID - 1, 1.0, _trunks[1]]]:
			var trees := _scatter(p, kind[1], kind[0], rng, kind[2], Vector2(0.8, 1.5), 0.0)
			trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			holder.add_child(trees)
			# Trunks you can't walk through, and that the camera keeps in front of.
			var mm := trees.multimesh
			for k in mm.instance_count:
				var t := mm.get_instance_transform(k)
				var shape := CylinderShape3D.new()
				shape.radius = kind[3] * t.basis.get_scale().x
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
	# Nothing grows under a cave's rock or in its halls (RegionFeatures.in_cave).
	var caves := RegionFeatures.caves_near(gen, Vector2(p.x * PATCH, p.y * PATCH), Vector2((p.x + 1) * PATCH, (p.y + 1) * PATCH))
	for i in grid:
		for j in grid:
			var x := (p.x * PATCH) + (i + rng.randf()) * cell
			var z := (p.y * PATCH) + (j + rng.randf()) * cell
			var keep := rng.randf()
			var life := Flora.life_at(x, z, _sources, _values, native)
			if life + keep * 0.35 < threshold + 0.1:
				continue
			if gen.normal(x, z).y < 0.85:
				continue
			if not caves.is_empty() and RegionFeatures.in_cave(caves, x, z):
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
static func _blades(root := Color(0.12, 0.22, 0.08), tip := Color(0.45, 0.7, 0.25)) -> Mesh:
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
		for tri: Array in [[base - side, root], [base + side, root], [base + lean + Vector3(0, h, 0), tip]]:
			st.set_color(tri[1])
			st.add_vertex(tri[0])
	st.generate_normals()
	st.set_material(_material())
	return st.commit()


## A clump of five flowers: thin green stems, each topped by a star of `petal`-coloured petals round a
## yellow eye, facing up.
static func _flowers(petal: Color) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var stem := Color(0.2, 0.42, 0.15)
	for f in 5:
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.25)
		var h := rng.randf_range(0.25, 0.5)
		var top := base + Vector3(rng.randf_range(-0.05, 0.05), h, rng.randf_range(-0.05, 0.05))
		var side := Vector3(-sin(a), 0, cos(a)) * 0.012
		for tri: Array in [[base - side, stem], [base + side, stem], [top, stem]]:
			st.set_color(tri[1])
			st.add_vertex(tri[0])
		var r := rng.randf_range(0.11, 0.16)
		for k in 6:
			var t0 := TAU * k / 6.0
			var t1 := TAU * (k + 0.5) / 6.0
			var t2 := TAU * (k + 1) / 6.0
			for tri: Array in [[top, Color(0.95, 0.8, 0.2)], [top + Vector3(cos(t0), 0.02, sin(t0)) * r * 0.45, petal], [top + Vector3(cos(t1), 0.03, sin(t1)) * r, petal],
					[top, Color(0.95, 0.8, 0.2)], [top + Vector3(cos(t1), 0.03, sin(t1)) * r, petal], [top + Vector3(cos(t2), 0.02, sin(t2)) * r * 0.45, petal]]:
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


## The trees from art/trees.glb (tools/blender/trees.py): a twisted conifer under drooping tiers, and an
## alien tree, its thick twisted trunk forking under a rounded crown; painted by vertex colour.
static func _tree_model(mesh_name: String) -> Mesh:
	var scene := (load("res://art/trees.glb") as PackedScene).instantiate()
	var found: Mesh = null
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name) == mesh_name:
			found = mi.mesh
	scene.free()
	assert(found != null, "trees.glb has no %s" % mesh_name)
	found.surface_set_material(0, _material())
	return found
