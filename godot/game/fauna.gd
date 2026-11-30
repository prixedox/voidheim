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
## A grazer's walk: a trot (diagonal legs together) of STRIDE m a cycle, each leg swinging up to SWING
## radians from its hip, which stands HIP m up. Now and then one stops to graze a while, its legs still.
const STRIDE := 1.1
const SWING := 0.42
const HIP := 0.9
## Each leg's place in the cycle: front left, front right, back left, back right.
const LEG_PHASE: Array[float] = [0.0, PI, PI, 0.0]
## Where each leg hangs from (x, z of its hip), as the grazer is modelled (tools/blender/wildlife.py).
const LEG_AT: Array[Vector2] = [Vector2(-0.17, 0.42), Vector2(0.17, 0.42), Vector2(-0.17, -0.5), Vector2(0.17, -0.5)]
const GRAZE_CHANCE := 0.08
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
## [{pos: Vector3, heading: float, stride: float (the walk cycle's phase), pace: 0 … 1 (how fast it walks,
## eased), rest: s left grazing in place, legs: each leg's swing as last drawn}]
var grazers: Array[Dictionary] = []
## [{centre: Vector3, radius: float, phase: float}]
var birds: Array[Dictionary] = []
var _want := {}
var _grazer_view := MultiMeshInstance3D.new()
## The grazer's four legs, split off its body (see _split_legs), each drawn swinging from its hip.
var _leg_views: Array[MultiMeshInstance3D] = []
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
	var parts := _split_legs(_wildlife_mesh("grazer"))
	_grazer_view.multimesh = _multimesh(parts.body, GRAZERS)
	for leg: Mesh in parts.legs:
		var view := MultiMeshInstance3D.new()
		view.multimesh = _multimesh(leg, GRAZERS)
		_leg_views.append(view)
		add_child(view)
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
		g.rest = maxf(0.0, float(g.get("rest", 0.0)) - delta)
		if g.rest <= 0.0 and _rng.randf() < GRAZE_CHANCE * delta:
			g.rest = _rng.randf_range(2.0, 6.0)
		var walked := 0.0
		if g.rest <= 0.0:
			g.heading = float(g.heading) + _rng.randf_range(-0.4, 0.4) * delta
			var ahead := p + Vector3(sin(g.heading), 0, cos(g.heading)) * GRAZER_SPEED * delta
			var ground := gen.height(ahead.x, ahead.z)
			if ground < level + 0.3 or Flora.life_at(ahead.x, ahead.z, sources, values, native) < 0.3:
				g.heading = float(g.heading) + PI * 0.6
			else:
				g.pos = Vector3(ahead.x, ground, ahead.z)
				walked = GRAZER_SPEED * delta
		g.stride = float(g.get("stride", 0.0)) + walked / STRIDE * TAU
		g.pace = lerpf(float(g.get("pace", 0.0)), walked / maxf(delta, 0.0001) / GRAZER_SPEED, minf(1.0, delta * 6.0))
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
	for view in _leg_views:
		view.multimesh.visible_instance_count = grazers.size()
	for i in grazers.size():
		var g: Dictionary = grazers[i]
		var pace := float(g.get("pace", 0.0))
		# The body rises a little as each pair of legs passes under it.
		var bob := absf(cos(float(g.get("stride", 0.0)))) * 0.03 * pace
		var at := Transform3D(Basis(Vector3.UP, float(g.heading)), (g.pos as Vector3) + Vector3(0, bob, 0))
		gm.set_instance_transform(i, at)
		var swing := leg_swing(float(g.get("stride", 0.0)), pace)
		# Kept as drawn (the multimesh can't be read back without a renderer).
		g.legs = swing
		for k in _leg_views.size():
			var hip := Vector3(LEG_AT[k].x, HIP, LEG_AT[k].y)
			_leg_views[k].multimesh.set_instance_transform(i, at * Transform3D(Basis(Vector3.RIGHT, swing[k]), hip) * Transform3D(Basis(), -hip))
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


## Each leg's swing from its hip (radians about the hip's x axis; negative reaches forward) at `stride` (the
## walk cycle's phase) and `pace` (0 standing … 1 walking): a trot, diagonal legs together, still at rest.
static func leg_swing(stride: float, pace: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in 4:
		out.append(-SWING * clampf(pace, 0.0, 1.0) * sin(stride + LEG_PHASE[k]))
	return out


## Split the grazer's mesh into its body and its four legs (front left, front right, back left, back
## right): every connected piece that lies wholly within a leg's column under the hip (leg and hoof) goes
## to that leg, the rest stays the body. Materials are kept per surface.
static func _split_legs(mesh: Mesh) -> Dictionary:
	var body := ArrayMesh.new()
	var legs: Array[ArrayMesh] = [ArrayMesh.new(), ArrayMesh.new(), ArrayMesh.new(), ArrayMesh.new()]
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if index.is_empty():
			index = PackedInt32Array(range(verts.size()))
		# Connected pieces by shared vertex (union-find), then which leg's column each lies in, or -1.
		var root := PackedInt32Array(range(verts.size()))
		var find := func(v: int) -> int:
			while root[v] != v:
				root[v] = root[root[v]]
				v = root[v]
			return v
		for t in range(0, index.size(), 3):
			for e in 2:
				var a: int = find.call(index[t + e])
				var b: int = find.call(index[t + e + 1])
				if a != b:
					root[a] = b
		var piece := {}
		for v in verts.size():
			var r: int = find.call(v)
			var p := verts[v]
			var leg := -1
			for k in 4:
				if absf(p.x - LEG_AT[k].x) < 0.13 and absf(p.z - LEG_AT[k].y) < 0.16 and p.y < HIP + 0.12:
					leg = k
			if not piece.has(r):
				piece[r] = leg
			elif piece[r] != leg:
				piece[r] = -1
		var tris: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
		for t in range(0, index.size(), 3):
			var leg: int = piece[find.call(index[t])]
			tris[leg + 1].append_array([index[t], index[t + 1], index[t + 2]])
		for k in 5:
			if tris[k].is_empty():
				continue
			var out := arrays.duplicate()
			out[Mesh.ARRAY_INDEX] = tris[k]
			var target: ArrayMesh = body if k == 0 else legs[k - 1]
			target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
			target.surface_set_material(target.get_surface_count() - 1, mesh.surface_get_material(surface))
	return {"body": body, "legs": legs}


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
