## A point of interest (see Points): a signal beacon, a supply cache, a crashed probe, a cave mouth, a
## supply drop, a survey tower or an abandoned outpost, from
## art/points.glb (tools/blender/points.py), its lights glowing while it still holds something. E nearby
## searches it. The outpost is art/outpost.glb (tools/blender/outpost.py), a shelter you walk into: it
## collides as its mesh, and is searched from inside (Points.can_search).
class_name PointOfInterest
extends StaticBody3D

## kind -> [collision box size, its centre] (m).
const SHAPES := {
	"beacon": [Vector3(0.8, 4.4, 0.8), Vector3(0, 2.2, 0)],
	"supply_cache": [Vector3(1.6, 0.95, 1.1), Vector3(0, 0.47, 0)],
	"probe": [Vector3(1.3, 1.0, 1.3), Vector3(0, 0.45, 0)],
	"cave_mouth": [Vector3(6.4, 2.6, 1.6), Vector3(0, 1.0, -0.3)],
	"supply_drop": [Vector3(1.8, 1.4, 1.8), Vector3(0, 0.6, 0)],
	"survey_tower": [Vector3(2.0, 8.2, 2.0), Vector3(0, 4.1, 0)],
	"outpost": [Vector3(4.2, 2.7, 3.2), Vector3(0, 1.35, 0)],
}
## kind -> where its light hangs, for kinds whose light isn't low by the front.
const LIGHTS := {"beacon": Vector3(0, 4.35, 0), "survey_tower": Vector3(0, 8.2, 0), "outpost": Vector3(0.6, 2.3, 1.9)}

static var _meshes := {}

var id: String
var kind: String
var _light: OmniLight3D
var _glow: StandardMaterial3D
var _time := 0.0


## How far the ground falls away under it (m): a rock plinth fills that much under its floor.
var plinth := 0.0


func _init(point_id: String, point_kind: String, plinth_depth := 0.0) -> void:
	id = point_id
	kind = point_kind
	plinth = plinth_depth


func _ready() -> void:
	if _meshes.is_empty():
		var scene := (load("res://art/points.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(mi.name)] = mi.mesh
		scene.free()
		var walk_in := (load("res://art/outpost.glb") as PackedScene).instantiate()
		_meshes["outpost"] = (walk_in.find_child("outpost", true, false) as MeshInstance3D).mesh
		walk_in.free()
	assert(_meshes.has(kind), "points.glb has no %s (has %s)" % [kind, _meshes.keys()])
	_glow = StandardMaterial3D.new()
	_glow.albedo_color = Color(1.0, 0.55, 0.2)
	_glow.emission_enabled = true
	_glow.emission = Color(1.0, 0.5, 0.15)
	_glow.emission_energy_multiplier = 3.0
	# Frontier kit: scuffed white casings with orange paint, like the pod's.
	var paint := {
		"Hull": Hull.material(Color(0.66, 0.66, 0.64), 0.5, 0.2, 0.6, 0.6),
		"Trim": Hull.material(Color(0.9, 0.38, 0.1), 0.4, 0.1, 0.5, 0.5),
		"Dark": Hull.material(Color(0.04, 0.04, 0.045), 0.6, 0.6, 0.2, 0.3),
		"Light": _glow,
		"Rock": Surface.material(Surface.Pattern.ROCK, Color(0.4, 0.37, 0.35), 0.9, 0.0, 2.0),
	}
	var mesh := MeshInstance3D.new()
	mesh.mesh = _meshes[kind]
	for i in mesh.mesh.get_surface_count():
		var slot := mesh.mesh.surface_get_material(i).resource_name
		assert(paint.has(slot), "no paint for slot %s of the %s" % [slot, kind])
		mesh.set_surface_override_material(i, paint[slot])
	add_child(mesh)
	var col := CollisionShape3D.new()
	if kind == "outpost":
		col.shape = _walk_in_shape()
	else:
		var box := BoxShape3D.new()
		box.size = SHAPES[kind][0]
		col.shape = box
		col.position = SHAPES[kind][1]
	add_child(col)
	if plinth > 0.05:
		_add_plinth(paint.Rock)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.6, 0.25)
	_light.light_energy = 1.6
	_light.omni_range = 7.0
	_light.position = LIGHTS.get(kind, Vector3(0, 1.2, 0.8))
	add_child(_light)


## A rock plinth under its footprint, from just under its floor down past the lowest ground beneath it.
func _add_plinth(rock: Material) -> void:
	var size: Vector2 = SHAPES[kind][0].x * Vector2.ONE if kind != "outpost" else Vector2(SHAPES.outpost[0].x, SHAPES.outpost[0].z)
	var depth := plinth + 0.6
	var box := BoxMesh.new()
	box.size = Vector3(size.x + 0.3, depth, size.y + 0.3)
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.name = "Plinth"
	mi.material_override = rock
	mi.position = Vector3(0, -depth / 2 - 0.01, 0)
	add_child(mi)
	var shape := BoxShape3D.new()
	shape.size = box.size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = mi.position
	add_child(col)


static var _outpost_shape: Shape3D


## The outpost's walls, deck and furniture as they stand, so its doorway lets you in.
static func _walk_in_shape() -> Shape3D:
	if _outpost_shape == null:
		_outpost_shape = (_meshes["outpost"] as Mesh).create_trimesh_shape()
	return _outpost_shape


## Searched: its lights go out.
func searched() -> void:
	_light.visible = false
	_glow.emission_enabled = false
	_glow.albedo_color = Color(0.25, 0.22, 0.2)
	set_process(false)


func _process(delta: float) -> void:
	# A beacon still calling blinks, a second on and off, so it reads at a distance at night.
	if kind == "beacon" or kind == "survey_tower":
		_time += delta
		var on := fmod(_time, 1.6) < 0.8
		_light.light_energy = 2.4 if on else 0.3
		_glow.emission_energy_multiplier = 4.0 if on else 0.6
