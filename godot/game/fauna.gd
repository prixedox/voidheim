## Animal life once the moon reaches Grass: fish swimming in the lakes around you, and insects
## fluttering over living ground; more of both at the Insects and Fish stages, grazing herds at Animals
## and flocks of birds wheeling overhead in a Living World. All harmless, drawn near you only; a fish can
## be caught while swimming.
class_name Fauna
extends Node3D

## The most fish and insects kept around you (see counts), and how far out (metres).
const FISH := 60
const FISH_RANGE := 45.0
const INSECTS := 110
const INSECT_RANGE := 30.0
const GRAZERS := 16
const GRAZER_RANGE := 60.0
const GRAZER_SPEED := 0.8
const BIRDS := 18
const BIRD_RANGE := 70.0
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
## [{pos: Vector3, heading: float}]
var grazers: Array[Dictionary] = []
## [{centre: Vector3, radius: float, phase: float}]
var birds: Array[Dictionary] = []
var _want := {}
var _grazer_view := MultiMeshInstance3D.new()
var _bird_view := MultiMeshInstance3D.new()
var _rng := RandomNumberGenerator.new()
var _fish_view := MultiMeshInstance3D.new()
var _insect_view := MultiMeshInstance3D.new()
var _time := 0.0
## 0 … 1: how dark it is, so insects glow as fireflies at night once the Insects stage comes.
var night := 0.0
var _insect_glow: StandardMaterial3D


func _init(terrain: TerrainGen) -> void:
	gen = terrain
	_rng.seed = 7
	_fish_view.multimesh = _multimesh(_fish_mesh(), FISH)
	_insect_view.multimesh = _multimesh(_insect_mesh(), INSECTS)
	_insect_glow = (_insect_view.multimesh.mesh as QuadMesh).material as StandardMaterial3D
	_fish_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_insect_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fish_view)
	add_child(_insect_view)
	_grazer_view.multimesh = _multimesh(_wildlife_mesh("grazer"), GRAZERS)
	_bird_view.multimesh = _multimesh(_wildlife_mesh("bird"), BIRDS)
	_bird_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_grazer_view)
	add_child(_bird_view)


## How many of each kind of life live around you at a planet's `values`.
static func counts(values: Dictionary) -> Dictionary:
	if not Terraform.reached(values, STAGE):
		return {"fish": 0, "insects": 0, "grazers": 0, "birds": 0}
	return {
		"fish": FISH if Terraform.reached(values, "fish") else 24,
		"insects": INSECTS if Terraform.reached(values, "insects") else 40,
		"grazers": GRAZERS if Terraform.reached(values, "living") else 10 if Terraform.reached(values, "animals") else 0,
		"birds": BIRDS if Terraform.reached(values, "living") else 0,
	}


## Move what lives around `focus`; `level` is the water's height, `sources` and `values` say where
## the ground is alive (see Flora).
func step(delta: float, focus: Vector3, level: float, sources: Array, values: Dictionary, native: float = 0.0) -> void:
	_time += delta
	_want = counts(values)
	# Fewer wanted (the planet can't lose a stage, but a world switch can): drop the extras.
	fish.resize(mini(fish.size(), int(_want.fish)))
	insects.resize(mini(insects.size(), int(_want.insects)))
	grazers.resize(mini(grazers.size(), int(_want.grazers)))
	birds.resize(mini(birds.size(), int(_want.birds)))
	_step_fish(delta, focus, level)
	_step_insects(focus, level, sources, values, native)
	_step_grazers(delta, focus, level, sources, values, native)
	_step_birds(focus)
	_insect_glow.emission_energy_multiplier = firefly_glow(values, night)
	_draw()


## How brightly the insects glow: faintly by day, as fireflies at night once the Insects stage comes.
static func firefly_glow(values: Dictionary, dark: float) -> float:
	return 1.0 + (5.0 * dark if Terraform.reached(values, "insects") else 0.0)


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
		if fish.size() >= int(_want.fish):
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
		if insects.size() >= int(_want.insects):
			break
		var at := focus + Vector3(_rng.randf_range(-INSECT_RANGE, INSECT_RANGE), 0, _rng.randf_range(-INSECT_RANGE, INSECT_RANGE))
		var ground := gen.height(at.x, at.z)
		if ground > level and Flora.life_at(at.x, at.z, sources, values, native) > 0.4:
			at.y = ground + _rng.randf_range(0.4, 1.6)
			insects.append({"anchor": at, "phase": _rng.randf() * TAU})


## Herds amble over living ground, turning back from water and bare rock.
func _step_grazers(delta: float, focus: Vector3, level: float, sources: Array, values: Dictionary, native: float) -> void:
	for g: Dictionary in grazers.duplicate():
		var p: Vector3 = g.pos
		if Vector2(p.x - focus.x, p.z - focus.z).length() > GRAZER_RANGE * 1.3:
			grazers.erase(g)
			continue
		g.heading = float(g.heading) + _rng.randf_range(-0.4, 0.4) * delta
		var ahead := p + Vector3(sin(g.heading), 0, cos(g.heading)) * GRAZER_SPEED * delta
		var ground := gen.height(ahead.x, ahead.z)
		if ground < level + 0.3 or Flora.life_at(ahead.x, ahead.z, sources, values, native) < 0.3:
			g.heading = float(g.heading) + PI * 0.6
		else:
			g.pos = Vector3(ahead.x, ground, ahead.z)
	for i in SPAWN_TRIES:
		if grazers.size() >= int(_want.grazers):
			break
		# A herd: new grazers join near one already here, or start a herd of their own.
		var near: Vector3 = (grazers[_rng.randi() % grazers.size()].pos as Vector3) if not grazers.is_empty() and _rng.randf() < 0.7 else focus + Vector3(_rng.randf_range(-GRAZER_RANGE, GRAZER_RANGE), 0, _rng.randf_range(-GRAZER_RANGE, GRAZER_RANGE))
		var at := near + Vector3(_rng.randf_range(-4.0, 4.0), 0, _rng.randf_range(-4.0, 4.0))
		var ground := gen.height(at.x, at.z)
		if ground > level + 0.3 and Flora.life_at(at.x, at.z, sources, values, native) >= 0.3 and Vector2(at.x - focus.x, at.z - focus.z).length() > 12.0:
			grazers.append({"pos": Vector3(at.x, ground, at.z), "heading": _rng.randf() * TAU})


## Flocks wheel in wide circles high over you.
func _step_birds(focus: Vector3) -> void:
	for b: Dictionary in birds.duplicate():
		var c: Vector3 = b.centre
		if Vector2(c.x - focus.x, c.z - focus.z).length() > BIRD_RANGE * 1.3:
			birds.erase(b)
	while birds.size() < int(_want.birds):
		var flock: Vector3 = (birds[_rng.randi() % birds.size()].centre as Vector3) if not birds.is_empty() and _rng.randf() < 0.75 else focus + Vector3(_rng.randf_range(-BIRD_RANGE, BIRD_RANGE), 0, _rng.randf_range(-BIRD_RANGE, BIRD_RANGE))
		flock.y = gen.height(flock.x, flock.z) + _rng.randf_range(22.0, 38.0)
		birds.append({"centre": flock, "radius": _rng.randf_range(10.0, 18.0), "phase": _rng.randf() * TAU})


func _draw() -> void:
	var gm := _grazer_view.multimesh
	gm.visible_instance_count = grazers.size()
	for i in grazers.size():
		var g: Dictionary = grazers[i]
		var bob := absf(sin(_time * 3.0 + i)) * 0.04
		gm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(g.heading)), (g.pos as Vector3) + Vector3(0, bob, 0)))
	var bm := _bird_view.multimesh
	bm.visible_instance_count = birds.size()
	for i in birds.size():
		var b: Dictionary = birds[i]
		var t := _time * 0.35 + float(b.phase)
		var at: Vector3 = b.centre + Vector3(cos(t), 0.08 * sin(t * 3.0), sin(t)) * float(b.radius)
		var flap := 0.35 + absf(sin(_time * 7.0 + i))
		# Flying round the circle: facing along it, wings beating up and down.
		bm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -t).scaled(Vector3(1.0, flap, 1.0)), at))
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


## The grazer and the bird modelled in Blender (tools/blender/wildlife.py, art/wildlife.glb) by name.
static func _wildlife_mesh(name: String) -> Mesh:
	var scene := (preload("res://art/wildlife.glb") as PackedScene).instantiate()
	var found := scene.find_child(name, true, false) as MeshInstance3D
	assert(found != null, "wildlife.glb has no %s" % name)
	var mesh := found.mesh
	scene.free()
	return mesh


## Two bright wings on a dot; scaling it on x beats them.
static func _insect_mesh() -> Mesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.18, 0.1)
	quad.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.85, 0.3)
	m.emission_enabled = true
	m.emission = Color(0.6, 0.5, 0.15)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = m
	return quad
