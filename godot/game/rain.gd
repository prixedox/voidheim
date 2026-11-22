## Rain around the camera: streaks falling through a box that follows you, as many as the rain is heavy.
class_name VoidRain
extends GPUParticles3D

const MAX_DROPS := 2400


func _ready() -> void:
	amount = MAX_DROPS
	lifetime = 1.2
	visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 1, 22)
	pm.direction = Vector3(0.12, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 22.0
	pm.initial_velocity_max = 28.0
	pm.gravity = Vector3.ZERO
	process_material = pm
	var streak := QuadMesh.new()
	streak.size = Vector2(0.03, 0.9)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.8, 0.86, 0.95, 0.5)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	streak.material = m
	draw_pass_1 = streak
	emitting = false


func follow(focus: Vector3, strength: float) -> void:
	position = focus + Vector3(0, 16, 0)
	emitting = strength > 0.02
	amount_ratio = clampf(strength, 0.0, 1.0)
