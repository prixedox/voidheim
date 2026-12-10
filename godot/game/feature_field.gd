## The regions' signature places (see RegionFeatures), from art/features.glb (tools/blender/features.py):
## geysers that steam and erupt on the shared clock, smoking fumaroles, glowing crystal grottoes, caves
## you walk into (art/cave.glb, tools/blender/cave.py, standing on the floor TerrainGen levelled for them),
## and meteorites at impact sites. Static bodies with the models' own shapes, sunk to the lowest ground
## under them, rock painted in the world's colour.
class_name FeatureField
extends Node3D

## Past this far features are hidden (m).
const DRAW_DISTANCE := 1400.0

static var _meshes := {}
static var _shapes := {}

## [{id, i, at: Vector3, plume: CPUParticles3D}] for every geyser vent; the world reads and erupts them.
var geysers: Array[Dictionary] = []
var _rock: Material
static var _crystal: Material


func _init(gen: TerrainGen, tint: Color) -> void:
	if _meshes.is_empty():
		var scene := (load("res://art/features.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(mi.name)] = mi.mesh
			_shapes[String(mi.name)] = mi.mesh.create_trimesh_shape()
		scene.free()
		# features.glb's old cave mound is left unused.
		_shapes.erase("cave")
		# One model per cave layout (RegionFeatures.CAVE_LAYOUTS): "cave", "cave_1", "cave_2".
		for n in RegionFeatures.CAVE_LAYOUTS.size():
			var key := _cave_model(n)
			var cave := (load(RegionFeatures.CAVE_LAYOUTS[n].model) as PackedScene).instantiate()
			var mi := cave.find_child("cave", true, false) as MeshInstance3D
			_meshes[key] = mi.mesh
			# Only its rock collides: you walk through the den's bones and the grotto's crystals.
			for i in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(i)
				if mat != null and mat.resource_name == "Rock":
					var shape := ConcavePolygonShape3D.new()
					var arrays := mi.mesh.surface_get_arrays(i)
					var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
					var faces := PackedVector3Array()
					for k: int in arrays[Mesh.ARRAY_INDEX]:
						faces.append(verts[k])
					shape.set_faces(faces)
					_shapes[key] = shape
			assert(_shapes.has(key), "%s has no Rock surface" % RegionFeatures.CAVE_LAYOUTS[n].model)
			cave.free()
	_rock = Surface.material(Surface.Pattern.ROCK, (Color(0.42, 0.39, 0.37) * tint).clamp(), 0.9, 0.0, 3.0)
	for f: Dictionary in RegionFeatures.of(gen):
		var centre := Vector2(f.x, f.z)
		match str(f.kind):
			"geysers", "fumaroles":
				for i in (f.vents as Array).size():
					var v: Vector2 = f.vents[i]
					var body := _place(gen, "geyser" if f.kind == "geysers" else "fumarole", v, float(f.yaw) + i, 1.0, 1.2)
					var top := body.position + Vector3(0, 1.2 if f.kind == "geysers" else 1.3, 0)
					add_child(_wisp(top, f.kind == "fumaroles"))
					if f.kind == "geysers":
						var plume := _jet(top)
						add_child(plume)
						geysers.append({"id": f.id, "i": i, "at": top, "plume": plume})
			"grotto":
				for i in 4:
					var p := centre + Vector2.from_angle(float(f.yaw) + TAU * i / 4.0) * (3.0 + 2.5 * (i % 2))
					_place(gen, "crystal", p, float(f.yaw) + i * 1.3, 0.9 + 0.25 * i, 1.6)
				var lamp := OmniLight3D.new()
				lamp.light_color = Color(0.35, 0.85, 1.0)
				lamp.light_energy = 2.5
				lamp.omni_range = 16.0
				lamp.position = Vector3(centre.x, gen.height(centre.x, centre.y) + 3.0, centre.y)
				lamp.distance_fade_enabled = true
				lamp.distance_fade_begin = 250.0
				add_child(lamp)
			"cave":
				# On the floor levelled under its halls; its mouth faces downhill, its back in the slope.
				var body := _place(gen, _cave_model(int(f.get("layout", 0))), centre, float(f.yaw), 1.0, 0.0)
				body.position.y = float(f.floor)
				# Dark but for the grotto's crystals.
				var glow := OmniLight3D.new()
				glow.light_color = Color(0.35, 0.85, 1.0)
				glow.light_energy = 1.2
				glow.omni_range = 7.0
				glow.shadow_enabled = false
				var grotto := RegionFeatures.to_world(f, RegionFeatures.halls(f)[5][0])
				glow.position = Vector3(grotto.x, float(f.floor) + 2.0, grotto.y)
				glow.distance_fade_enabled = true
				glow.distance_fade_begin = 120.0
				add_child(glow)
			"impact":
				var rock := _place(gen, "meteorite", centre, float(f.yaw), 1.4, 1.8)
				var glow := OmniLight3D.new()
				glow.light_color = Color(1.0, 0.45, 0.15)
				glow.light_energy = 1.5
				glow.omni_range = 9.0
				glow.position = rock.position + Vector3(0, 1.5, 0)
				glow.distance_fade_enabled = true
				glow.distance_fade_begin = 250.0
				add_child(glow)


## The mesh key of cave layout `n`'s model.
static func _cave_model(n: int) -> String:
	return "cave" if n == 0 else "cave_%d" % n


## One model as a static body at `at` (x, z), turned `yaw`, scaled `size`, sunk to the lowest ground within
## `reach` metres so it never floats on a slope.
func _place(gen: TerrainGen, model: String, at: Vector2, yaw: float, size: float, reach: float) -> StaticBody3D:
	assert(_meshes.has(model), "features.glb has no %s (has %s)" % [model, _meshes.keys()])
	var ground := gen.height(at.x, at.y)
	for i in 6:
		var p := at + Vector2.from_angle(TAU * i / 6.0) * reach * size
		ground = minf(ground, gen.height(p.x, p.y))

	var body := StaticBody3D.new()
	body.position = Vector3(at.x, ground, at.y)
	body.rotation.y = yaw
	body.scale = Vector3.ONE * size
	var mesh := MeshInstance3D.new()
	mesh.mesh = _meshes[model]
	mesh.visibility_range_end = DRAW_DISTANCE
	for s in mesh.mesh.get_surface_count():
		var slot := mesh.mesh.surface_get_material(s).resource_name
		var look: Material = _rock if slot == "Rock" else paint(slot)
		if look != null:
			mesh.set_surface_override_material(s, look)
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	col.shape = _shapes[model]
	body.add_child(col)
	add_child(body)
	return body


## v14 S5: the lit paint for a model's ore veins and crystals, as an ore rock's (NodeLook), or null to keep
## the model's own. The glb's own glow on its own: in a cave's dark the veins and crystals showed as flat
## cut-outs, no light on them to shade them.
static func paint(slot: String) -> Material:
	match slot:
		"Vein":
			return Surface.material(Surface.Pattern.ROCK, NodeLook.VEINS.iron, 0.55, 0.35, 1.2)
		"Crystal":
			if _crystal == null:
				_crystal = NodeLook.material("crystal")
			return _crystal
	return null


## A thin wisp rising from a vent all the time: steam off a geyser, yellow-grey smoke off a fumarole.
func _wisp(at: Vector3, smoke: bool) -> CPUParticles3D:
	var p := Effects.plume(Color(0.75, 0.72, 0.55) if smoke else Color(0.92, 0.94, 0.96), 1.2, 10)
	p.position = at
	p.emitting = true
	return p


## A geyser's eruption: a tall column of steam and spray, off until it erupts.
func _jet(at: Vector3) -> CPUParticles3D:
	var p := Effects.plume(Color(0.95, 0.97, 1.0), 9.0, 60)
	p.position = at
	p.emitting = false
	return p
