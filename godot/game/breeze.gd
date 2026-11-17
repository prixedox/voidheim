## Dust ribbons near the ground: thin streaks of grit blowing low across bare land around the camera, so
## the air reads as moving even on a calm day. Fewer as life covers the ground.
class_name Breeze
extends GPUParticles3D


func _ready() -> void:
	amount = 160
	lifetime = 2.4
	visibility_aabb = AABB(Vector3(-25, -4, -25), Vector3(50, 8, 50))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20, 0.4, 20)
	pm.direction = Vector3(1, 0.02, 0.35)
	pm.spread = 6.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 6.0
	pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.scale_min = 1.0
	pm.scale_max = 2.6
	# Fading in and out over a ribbon's life, so none pops.
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	process_material = pm
	var ribbon := QuadMesh.new()
	ribbon.size = Vector2(1.6, 0.05)
	var m := StandardMaterial3D.new()
	# Lit, so the grit darkens with the sky instead of glowing at night.
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	# Min above max fades ribbons out with distance: far ones float where the ground drops away.
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 16.0
	m.distance_fade_max_distance = 6.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.75, 0.62, 0.48, 0.22)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	ribbon.material = m
	draw_pass_1 = ribbon


## Follow the ground under `focus`, as thick as `strength` (0 … 1), tinted `color`.
func follow(focus: Vector3, ground: float, strength: float, color: Color) -> void:
	position = Vector3(focus.x, ground + 0.5, focus.z)
	emitting = strength > 0.05
	amount_ratio = clampf(strength, 0.0, 1.0)
	((draw_pass_1 as QuadMesh).material as StandardMaterial3D).albedo_color = Color(color, 0.22)
