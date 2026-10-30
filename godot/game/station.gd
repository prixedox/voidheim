## A placed crafting station: the fabricator (a bench with a lit screen and an arm) or the smelter (a
## squat furnace glowing at its mouth). Built from primitives in code.
class_name Station
extends StaticBody3D

const KINDS := {"fabricator_kit": "fabricator", "smelter_kit": "smelter"}

var kind: String


func _init(station_kind: String) -> void:
	kind = station_kind


func _ready() -> void:
	var metal := Hull.material(Color(0.55, 0.57, 0.6), 0.5, 0.6, 0.45)
	var dark := Hull.material(Color(0.2, 0.2, 0.22), 0.4, 0.4, 0.6)
	var hot := _mat(Color(1.0, 0.45, 0.1), 0.5, 0.0)
	hot.emission_enabled = true
	hot.emission = Color(1.0, 0.45, 0.1)
	hot.emission_energy_multiplier = 3.0
	var screen := _mat(Color(0.2, 0.9, 0.8), 0.2, 0.0)
	screen.emission_enabled = true
	screen.emission = Color(0.2, 0.9, 0.8)
	screen.emission_energy_multiplier = 1.5
	match kind:
		"fabricator":
			_box(Vector3(1.8, 0.12, 0.9), metal, Vector3(0, 0.9, 0))
			for x: float in [-0.8, 0.8]:
				for z: float in [-0.35, 0.35]:
					_box(Vector3(0.08, 0.9, 0.08), dark, Vector3(x, 0.45, z))
			_box(Vector3(0.7, 0.45, 0.05), screen, Vector3(-0.4, 1.25, -0.38))
			_box(Vector3(0.1, 0.6, 0.1), dark, Vector3(0.6, 1.25, -0.2))
			_box(Vector3(0.5, 0.08, 0.08), dark, Vector3(0.4, 1.55, -0.2))
			_shape(Vector3(1.8, 1.0, 0.9), Vector3(0, 0.5, 0))
		"smelter":
			var body := CylinderMesh.new()
			body.top_radius = 0.65
			body.bottom_radius = 0.9
			body.height = 1.6
			_mesh(body, dark, Vector3(0, 0.8, 0))
			var stack := CylinderMesh.new()
			stack.top_radius = 0.18
			stack.bottom_radius = 0.22
			stack.height = 1.2
			_mesh(stack, metal, Vector3(0, 2.2, 0))
			_box(Vector3(0.6, 0.45, 0.3), hot, Vector3(0, 0.55, 0.72))
			var glow := OmniLight3D.new()
			glow.light_color = Color(1.0, 0.5, 0.2)
			glow.light_energy = 1.5
			glow.omni_range = 5.0
			glow.position = Vector3(0, 0.6, 1.1)
			add_child(glow)
			_shape(Vector3(1.6, 1.6, 1.6), Vector3(0, 0.8, 0))


func _box(size: Vector3, material: Material, at: Vector3) -> void:
	var b := BoxMesh.new()
	b.size = size
	_mesh(b, material, at)


func _mesh(mesh: Mesh, material: Material, at: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	add_child(m)


func _shape(size: Vector3, at: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var col := CollisionShape3D.new()
	col.shape = box
	col.position = at
	add_child(col)


func _mat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m
