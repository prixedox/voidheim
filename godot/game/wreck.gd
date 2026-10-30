## A Holders' wreck: a broken hull half sunk in the ground, torn plates around it and a faint beacon
## while it still holds something. E nearby to search it.
class_name Wreck
extends StaticBody3D

var id: String
var _beacon: OmniLight3D


func _init(wreck_id: String) -> void:
	id = wreck_id


func _ready() -> void:
	var hull := StandardMaterial3D.new()
	hull.albedo_color = Color(0.5, 0.48, 0.46)
	hull.roughness = 0.8
	hull.metallic = 0.4
	var burnt := StandardMaterial3D.new()
	burnt.albedo_color = Color(0.12, 0.1, 0.1)
	burnt.roughness = 0.9
	var body := CapsuleMesh.new()
	body.radius = 2.2
	body.height = 11.0
	_mesh(body, hull, Vector3(0, 0.6, 0), Vector3(PI / 2 - 0.25, 0, 0.35))
	var engine := CylinderMesh.new()
	engine.top_radius = 1.4
	engine.bottom_radius = 1.8
	engine.height = 2.0
	_mesh(engine, burnt, Vector3(0, 1.8, -5.2), Vector3(PI / 2 - 0.25, 0, 0.35))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	for i in 6:
		var plate := BoxMesh.new()
		plate.size = Vector3(rng.randf_range(1.0, 2.5), 0.12, rng.randf_range(0.8, 2.0))
		_mesh(plate, hull if i % 2 == 0 else burnt, Vector3(rng.randf_range(-7, 7), 0.1, rng.randf_range(-8, 8)), Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4)))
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


func _mesh(mesh: Mesh, material: Material, at: Vector3, rot: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	m.rotation = rot
	add_child(m)
