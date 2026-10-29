## The crashed landing pod: shelter at the start. Its life support keeps a bubble of breathable air around
## it, where oxygen refills and wounds heal.
class_name Pod
extends StaticBody3D

const AIR_RADIUS := 12.0


func _ready() -> void:
	var hull := StandardMaterial3D.new()
	hull.albedo_color = Color(0.86, 0.87, 0.88)
	hull.roughness = 0.4
	hull.metallic = 0.3
	var scorch := StandardMaterial3D.new()
	scorch.albedo_color = Color(0.12, 0.1, 0.09)
	scorch.roughness = 0.9
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.3, 1.0, 0.8)
	glow.emission_enabled = true
	glow.emission = Color(0.3, 1.0, 0.8)
	glow.emission_energy_multiplier = 2.5
	# Half buried and tipped over: a capsule hull, heat shield and a lit hatch.
	var body := Node3D.new()
	body.rotation = Vector3(0.0, 0.4, 1.25)
	body.position = Vector3(0, 1.0, 0)
	add_child(body)
	var capsule := CapsuleMesh.new()
	capsule.radius = 1.3
	capsule.height = 4.4
	_part(body, capsule, hull, Vector3.ZERO)
	var shield := CylinderMesh.new()
	shield.top_radius = 1.45
	shield.bottom_radius = 1.6
	shield.height = 0.4
	_part(body, shield, scorch, Vector3(0, -2.0, 0))
	var hatch := BoxMesh.new()
	hatch.size = Vector3(0.9, 1.2, 0.1)
	_part(body, hatch, glow, Vector3(0, 0.4, 1.28))
	var light := OmniLight3D.new()
	light.light_color = Color(0.4, 1.0, 0.85)
	light.light_energy = 2.0
	light.omni_range = AIR_RADIUS
	light.position = Vector3(0, 2.5, 0)
	add_child(light)
	var shape := CapsuleShape3D.new()
	shape.radius = 1.3
	shape.height = 4.4
	var col := CollisionShape3D.new()
	col.shape = shape
	col.rotation = body.rotation
	col.position = body.position
	add_child(col)


func breathable_at(point: Vector3) -> bool:
	return point.distance_to(global_position) < AIR_RADIUS


func _part(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	parent.add_child(m)
