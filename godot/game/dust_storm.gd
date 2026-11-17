## Dust storm around the camera: grit driven sideways through a box that follows you, thicker as the
## storm blows harder.
class_name DustStorm
extends GPUParticles3D

const MAX_GRAINS := 1800


func _ready() -> void:
	amount = MAX_GRAINS
	lifetime = 1.6
	# A storm starting (or a game loaded into one) begins full of grit, not with a first gust.
	preprocess = lifetime
	visibility_aabb = AABB(Vector3(-30, -15, -30), Vector3(60, 30, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 6, 22)
	pm.direction = Vector3(1, -0.05, 0.35)
	pm.spread = 8.0
	pm.initial_velocity_min = 14.0
	pm.initial_velocity_max = 22.0
	pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.8
	pm.scale_min = 0.5
	pm.scale_max = 1.6
	process_material = pm
	var streak := QuadMesh.new()
	streak.size = Vector2(0.9, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.72, 0.56, 0.4, 0.4)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	streak.material = m
	draw_pass_1 = streak
	emitting = false


## Follow `focus` with grit as thick as `strength` (0 … 1), tinted `color`.
func follow(focus: Vector3, strength: float, color: Color) -> void:
	position = focus
	emitting = strength > 0.05
	amount_ratio = clampf(strength, 0.0, 1.0)
	((draw_pass_1 as QuadMesh).material as StandardMaterial3D).albedo_color = Color(color, 0.4)
