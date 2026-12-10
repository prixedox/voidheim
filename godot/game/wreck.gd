## A Holders' wreck: a broken hull half sunk in the ground, torn plates around it and a faint beacon
## while it still holds something. E nearby to search it.
class_name Wreck
extends StaticBody3D

var id: String
var _beacon: OmniLight3D


## v14 N1: the paint outlives the meshes wearing it. Held only by them, a material went with the first mesh
## freed while the render still had it, and every wreck printed "Parameter material is null" as it went.
var _paint := {}


func _init(wreck_id: String) -> void:
	id = wreck_id


func _ready() -> void:
	# Old plating, grimy and sand-scoured; the burnt parts charred to near black.
	var hull := Hull.material(Color(0.5, 0.48, 0.46), 0.9, 0.4, 0.7, 0.9)
	var burnt := Hull.material(Color(0.12, 0.1, 0.1), 0.6, 0.2, 0.9, 1.0)
	# Its runes glow the same red as the altars'.
	var rune := StandardMaterial3D.new()
	rune.albedo_color = Color(0.9, 0.3, 0.2)
	rune.emission_enabled = true
	rune.emission = Color(1.0, 0.3, 0.15)
	rune.emission_energy_multiplier = 1.5
	var paint := {"Hull": hull, "Burnt": burnt, "Dark": Hull.material(Color(0.05, 0.06, 0.07), 0.6, 0.6, 0.15, 0.3), "Rune": rune}
	_paint = paint
	var meshes := _meshes()
	# The broken hull modelled in Blender (tools/blender/wreck.py), tipped nose-up into the ground.
	var body := _dressed(meshes.wreck, paint)
	body.position = Vector3(0, 0.6, 0)
	body.rotation = Vector3(PI / 2 - 0.25, 0, 0.35)
	add_child(body)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	for i in 6:
		var plate := _dressed(meshes.wreck_plate, {"Hull": hull if i % 2 == 0 else burnt})
		plate.scale = Vector3.ONE * rng.randf_range(1.2, 2.4)
		plate.position = Vector3(rng.randf_range(-7, 7), 0.1, rng.randf_range(-8, 8))
		plate.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
		add_child(plate)
	var shape := CapsuleShape3D.new()
	shape.radius = 2.2
	shape.height = 11.0
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, 0.6, 0)
	col.rotation = Vector3(PI / 2 - 0.25, 0, 0.35)
	add_child(col)
	_beacon = OmniLight3D.new()
	_beacon.light_color = Color(1.0, 0.75, 0.3)
	_beacon.light_energy = 2.0
	_beacon.omni_range = 9.0
	_beacon.position = Vector3(0, 3.0, 0)
	add_child(_beacon)


## Searched: the beacon goes out.
func searched() -> void:
	_beacon.visible = false


## The wreck's meshes from art/wreck.glb by name.
func _meshes() -> Dictionary:
	var scene := (preload("res://art/wreck.glb") as PackedScene).instantiate()
	var out := {}
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		out[String(mi.name)] = mi.mesh
	scene.free()
	assert(out.has("wreck") and out.has("wreck_plate"), "wreck.glb lacks its parts: %s" % [out.keys()])
	return out


## An instance of `mesh` with each material slot painted from `paint`.
func _dressed(mesh: Mesh, paint: Dictionary) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	for i in mesh.get_surface_count():
		var slot := mesh.surface_get_material(i).resource_name
		assert(paint.has(slot), "no paint for slot %s of the wreck" % slot)
		m.set_surface_override_material(i, paint[slot])
	return m
