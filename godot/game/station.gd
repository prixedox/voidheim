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
			# Readout lines across the screen, a toolbox and a coil of wire on the bench.
			for i in 4:
				_box(Vector3(0.5 - i * 0.08, 0.025, 0.01), dark, Vector3(-0.45 + i * 0.03, 1.38 - i * 0.08, -0.35))
			_box(Vector3(0.45, 0.2, 0.25), _mat(Color(0.85, 0.3, 0.15), 0.6, 0.2), Vector3(0.45, 1.06, 0.15))
			var coil := TorusMesh.new()
			coil.inner_radius = 0.07
			coil.outer_radius = 0.13
			_mesh(coil, _mat(Color(0.9, 0.55, 0.2), 0.4, 0.6), Vector3(-0.2, 0.98, 0.2))
			_box(Vector3(0.1, 0.6, 0.1), dark, Vector3(0.6, 1.25, -0.2))
			_box(Vector3(0.5, 0.08, 0.08), dark, Vector3(0.4, 1.55, -0.2))
			_shape(Vector3(1.8, 1.0, 0.9), Vector3(0, 0.5, 0))
		"smelter":
			var body := CylinderMesh.new()
			body.top_radius = 0.65
			body.bottom_radius = 0.9
			body.height = 1.6
			_mesh(body, dark, Vector3(0, 0.8, 0))
			# Iron bands round the furnace.
			for y: float in [0.35, 1.1]:
				# Just proud of the body, which narrows from 0.9 at the foot to 0.65 at the top.
				var r := 0.9 - y / 1.6 * 0.25 + 0.03
				var band := CylinderMesh.new()
				band.top_radius = r
				band.bottom_radius = r
				band.height = 0.1
				_mesh(band, metal, Vector3(0, y, 0))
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
			glow.name = "Glow"
			add_child(glow)
			# Smoke curling up out of the stack.
			var smoke := CPUParticles3D.new()
			smoke.amount = 14
			smoke.lifetime = 4.0
			smoke.position = Vector3(0, 2.85, 0)
			smoke.direction = Vector3.UP
			smoke.spread = 10.0
			smoke.initial_velocity_min = 0.6
			smoke.initial_velocity_max = 1.0
			smoke.gravity = Vector3(0.25, 0.1, 0)
			smoke.scale_amount_min = 0.5
			smoke.scale_amount_max = 1.0
			var grow := Curve.new()
			grow.add_point(Vector2(0.0, 0.3))
			grow.add_point(Vector2(1.0, 1.4))
			smoke.scale_amount_curve = grow
			var fade := Gradient.new()
			fade.set_color(0, Color(0.35, 0.33, 0.32, 0.5))
			fade.set_color(1, Color(0.5, 0.48, 0.46, 0.0))
			smoke.color_ramp = fade
			var puff := SphereMesh.new()
			puff.radius = 0.3
			puff.height = 0.5
			puff.radial_segments = 8
			puff.rings = 4
			var pm := StandardMaterial3D.new()
			pm.vertex_color_use_as_albedo = true
			pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			puff.material = pm
			smoke.mesh = puff
			smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(smoke)
			_shape(Vector3(1.6, 1.6, 1.6), Vector3(0, 0.8, 0))


var _time := 0.0


## The furnace's light flickers like a fire.
func _process(delta: float) -> void:
	var glow := get_node_or_null("Glow") as OmniLight3D
	if glow == null:
		set_process(false)
		return
	_time += delta
	glow.light_energy = 1.5 + 0.35 * sin(_time * 11.0) * sin(_time * 7.3 + 1.1)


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
