## Animal life once the moon reaches Grass: fish swimming in the lakes around you, and insects
## fluttering over living ground. Both are drawn near you only; a fish can be caught while swimming.
class_name Fauna
extends Node3D

## Fish and insects kept around you, and how far out (metres).
const FISH := 24
const FISH_RANGE := 45.0
const INSECTS := 40
const INSECT_RANGE := 30.0
const FISH_SPEED := 1.6
## New fish and insects tried per frame, so filling the area costs little.
const SPAWN_TRIES := 6
## The stage animal life arrives with.
const STAGE := "grass"

var gen: TerrainGen
## [{pos: Vector3, heading: float}]
var fish: Array[Dictionary] = []
## [{anchor: Vector3, phase: float}]
var insects: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _fish_view := MultiMeshInstance3D.new()
var _insect_view := MultiMeshInstance3D.new()
var _time := 0.0


func _init(terrain: TerrainGen) -> void:
	gen = terrain
	_rng.seed = 7
	_fish_view.multimesh = _multimesh(_fish_mesh(), FISH)
	_insect_view.multimesh = _multimesh(_insect_mesh(), INSECTS)
	_fish_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_insect_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fish_view)
	add_child(_insect_view)


## Move what lives around `focus`; `level` is the water's height, `sources` and `values` say where
## the ground is alive (see Flora).
func step(delta: float, focus: Vector3, level: float, sources: Array, values: Dictionary, native: float = 0.0) -> void:
	_time += delta
	if not Terraform.reached(values, STAGE):
		fish.clear()
		insects.clear()
		_draw()
		return
	_step_fish(delta, focus, level)
	_step_insects(focus, level, sources, values, native)
	_draw()


## Catch the nearest fish within `reach` of `at`; true if one was caught.
func catch_near(at: Vector3, reach: float) -> bool:
	var best := -1
	var best_d := reach
	for i in fish.size():
		var d: float = (fish[i].pos as Vector3).distance_to(at)
		if d <= best_d:
			best = i
			best_d = d
	if best < 0:
		return false
	fish.remove_at(best)
	return true


func _step_fish(delta: float, focus: Vector3, level: float) -> void:
	for f: Dictionary in fish.duplicate():
		var p: Vector3 = f.pos
		if Vector2(p.x - focus.x, p.z - focus.z).length() > FISH_RANGE * 1.3:
			fish.erase(f)
			continue
		f.heading = float(f.heading) + _rng.randf_range(-1.0, 1.0) * delta
		var ahead := p + Vector3(sin(f.heading), 0, cos(f.heading)) * FISH_SPEED * delta
		# Turn back from the shallows rather than swim onto land.
		if gen.height(ahead.x, ahead.z) > level - 1.0:
			f.heading = float(f.heading) + PI * 0.75
		else:
			f.pos = ahead
	for i in SPAWN_TRIES:
		if fish.size() >= FISH:
			break
		var at := focus + Vector3(_rng.randf_range(-FISH_RANGE, FISH_RANGE), 0, _rng.randf_range(-FISH_RANGE, FISH_RANGE))
		var bottom := gen.height(at.x, at.z)
		if bottom < level - 1.5:
			at.y = _rng.randf_range(bottom + 0.5, level - 0.6)
			fish.append({"pos": at, "heading": _rng.randf() * TAU})


func _step_insects(focus: Vector3, level: float, sources: Array, values: Dictionary, native: float) -> void:
	for b: Dictionary in insects.duplicate():
		var a: Vector3 = b.anchor
		if Vector2(a.x - focus.x, a.z - focus.z).length() > INSECT_RANGE * 1.3:
			insects.erase(b)
	for i in SPAWN_TRIES:
		if insects.size() >= INSECTS:
			break
		var at := focus + Vector3(_rng.randf_range(-INSECT_RANGE, INSECT_RANGE), 0, _rng.randf_range(-INSECT_RANGE, INSECT_RANGE))
		var ground := gen.height(at.x, at.z)
		if ground > level and Flora.life_at(at.x, at.z, sources, values, native) > 0.4:
			at.y = ground + _rng.randf_range(0.4, 1.6)
			insects.append({"anchor": at, "phase": _rng.randf() * TAU})


func _draw() -> void:
	var fm := _fish_view.multimesh
	fm.visible_instance_count = fish.size()
	for i in fish.size():
		var f: Dictionary = fish[i]
		var wiggle := sin(_time * 8.0 + i) * 0.15
		fm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(f.heading) + wiggle), f.pos))
	var im := _insect_view.multimesh
	im.visible_instance_count = insects.size()
	for i in insects.size():
		var b: Dictionary = insects[i]
		var t := _time + float(b.phase)
		# Loose loops around where it hovers, wings beating fast.
		var at: Vector3 = b.anchor + Vector3(sin(t * 0.9) * 1.2, sin(t * 2.3) * 0.3, cos(t * 0.7) * 1.2)
		var beat := 0.3 + absf(sin(t * 18.0))
		im.set_instance_transform(i, Transform3D(Basis(Vector3.UP, t * 0.9).scaled(Vector3(beat, 1.0, 1.0)), at))


static func _multimesh(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	return mm


## A slim body pointing along +z with a tail fin.
static func _fish_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nose := Vector3(0, 0, 0.3)
	var top := Vector3(0, 0.08, 0)
	var bottom := Vector3(0, -0.08, 0)
	var left := Vector3(-0.06, 0, 0)
	var right := Vector3(0.06, 0, 0)
	var tail := Vector3(0, 0, -0.25)
	for tri: Array in [[nose, top, right], [nose, right, bottom], [nose, bottom, left], [nose, left, top], [tail, right, top], [tail, bottom, right], [tail, left, bottom], [tail, top, left], [tail, Vector3(0, 0.1, -0.4), Vector3(0, -0.1, -0.4)]]:
		for v: Vector3 in tri:
			st.add_vertex(v)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.55, 0.3)
	m.metallic = 0.5
	m.roughness = 0.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	return mesh


## Two bright wings on a dot; scaling it on x beats them.
static func _insect_mesh() -> Mesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.16)
	quad.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.85, 0.3)
	m.emission_enabled = true
	m.emission = Color(0.6, 0.5, 0.15)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.material = m
	return quad
