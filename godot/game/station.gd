## A placed crafting station: the fabricator (a bench with a lit screen and an arm) or the smelter (a
## squat furnace glowing at its mouth), modelled in Blender (tools/blender/stations.py).
class_name Station
extends StaticBody3D

const KINDS := {"fabricator_kit": "fabricator", "smelter_kit": "smelter", "tool_rack_kit": "tool_rack", "lathe_kit": "lathe", "galley_kit": "galley"}

var kind: String


func _init(station_kind: String) -> void:
	kind = station_kind


func _ready() -> void:
	# Off-white shell plates and bumpers on gunmetal, as on the concepts (art_refs/concepts/fabricator.jpeg, smelter.jpeg).
	var metal := Hull.material(Color(0.86, 0.84, 0.79), 0.5, 0.15, 0.5)
	var dark := Hull.material(Color(0.34, 0.34, 0.36), 0.4, 0.4, 0.6)
	var hot := _mat(Color(1.0, 0.45, 0.1), 0.5, 0.0)
	hot.emission_enabled = true
	hot.emission = Color(1.0, 0.45, 0.1)
	hot.emission_energy_multiplier = 3.0
	var screen := _mat(Color(0.2, 0.9, 0.8), 0.2, 0.0)
	screen.emission_enabled = true
	screen.emission = Color(0.2, 0.9, 0.8)
	screen.emission_energy_multiplier = 1.5
	var paint := {"Metal": metal, "Dark": dark, "Screen": screen, "Hot": hot, "Accent": _mat(Color(0.85, 0.3, 0.15), 0.6, 0.2),
		"Copper": _mat(Color(0.9, 0.55, 0.2), 0.4, 0.6)}
	add_child(_dressed(kind, paint))
	match kind:
		"fabricator":
			_shape(Vector3(1.8, 1.0, 0.9), Vector3(0, 0.5, 0))
		"tool_rack":
			_shape(Vector3(1.5, 1.9, 0.5), Vector3(0, 0.95, 0.1))
		"lathe":
			_shape(Vector3(1.7, 1.3, 0.6), Vector3(0, 0.65, 0))
		"galley":
			_shape(Vector3(1.64, 0.95, 0.72), Vector3(0, 0.47, 0))
		"smelter":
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
			# The stack's mouth: STACK in tools/blender/stations.py.
			smoke.position = Vector3(0.66, 2.3, -0.5)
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


## The station's model from art/stations.glb, each material slot painted from `paint`.
func _dressed(mesh_name: String, paint: Dictionary) -> MeshInstance3D:
	var scene := (preload("res://art/stations.glb") as PackedScene).instantiate()
	var found := scene.find_child(mesh_name, true, false) as MeshInstance3D
	assert(found != null, "stations.glb has no %s" % mesh_name)
	var m := MeshInstance3D.new()
	m.mesh = found.mesh
	scene.free()
	for i in m.mesh.get_surface_count():
		var slot := m.mesh.surface_get_material(i).resource_name
		assert(paint.has(slot), "no paint for slot %s of %s" % [slot, mesh_name])
		m.set_surface_override_material(i, paint[slot])
	return m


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
