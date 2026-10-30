## The crashed landing pod: shelter at the start. Its life support keeps a bubble of breathable air around
## it, where oxygen refills and wounds heal.
class_name Pod
extends StaticBody3D

const AIR_RADIUS := 12.0


func _ready() -> void:
	var hull := Hull.material(Color(0.86, 0.87, 0.88), 0.8, 0.3, 0.4, 0.5)
	var scorch := Hull.material(Color(0.12, 0.1, 0.09), 0.5, 0.2, 0.9, 1.0)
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
	# The hatch: a dark frame, lit from inside, its door hanging open beside it.
	var frame := BoxMesh.new()
	frame.size = Vector3(1.1, 1.4, 0.12)
	_part(body, frame, scorch, Vector3(0, 0.4, 1.24))
	var hatch := BoxMesh.new()
	hatch.size = Vector3(0.85, 1.15, 0.1)
	_part(body, hatch, glow, Vector3(0, 0.4, 1.29))
	var door := MeshInstance3D.new()
	door.mesh = hatch
	door.material_override = hull
	door.position = Vector3(0.75, 0.4, 1.55)
	door.rotation.y = -1.1
	body.add_child(door)
	# Fins round the base, one bent by the landing.
	for i in 3:
		var fin := BoxMesh.new()
		fin.size = Vector3(0.08, 1.1, 0.7)
		var f := MeshInstance3D.new()
		f.mesh = fin
		f.material_override = scorch
		var a := TAU * i / 3.0 + 0.5
		f.position = Vector3(cos(a) * 1.35, -1.4, sin(a) * 1.35)
		f.rotation = Vector3(0.0, -a, 0.35 if i == 1 else 0.0)
		body.add_child(f)
	# An antenna mast near the nose, snapped and leaning.
	var mast := CylinderMesh.new()
	mast.top_radius = 0.03
	mast.bottom_radius = 0.05
	mast.height = 1.6
	var m := MeshInstance3D.new()
	m.mesh = mast
	m.material_override = scorch
	m.position = Vector3(0.4, 2.6, 0.3)
	m.rotation = Vector3(0.5, 0.0, 0.4)
	body.add_child(m)
	# Torn-off plating strewn around, half buried.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 7:
		var bit := BoxMesh.new()
		bit.size = Vector3(rng.randf_range(0.3, 0.9), rng.randf_range(0.05, 0.15), rng.randf_range(0.3, 0.7))
		var d := MeshInstance3D.new()
		d.mesh = bit
		d.material_override = hull if i % 3 == 0 else scorch
		var a := rng.randf() * TAU
		var r := rng.randf_range(3.5, 9.0)
		d.position = Vector3(cos(a) * r, 0.0, sin(a) * r)
		d.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))
		add_child(d)
	# Its light: soft, falling off well before the edge of the air it keeps, not a hard-edged pool.
	var light := OmniLight3D.new()
	light.light_color = Color(0.4, 1.0, 0.85)
	light.light_energy = 1.2
	light.omni_range = AIR_RADIUS * 0.8
	light.omni_attenuation = 2.2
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
