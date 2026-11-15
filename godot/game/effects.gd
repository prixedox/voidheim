## Small one-shot effects: a burst of chips and dust where a tool strikes.
class_name Effects
extends RefCounted


## A soft puff of dust that swells and fades: footsteps, landings. `size` scales it.
static func dust(parent: Node, at: Vector3, color: Color, size: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = 5
	p.lifetime = 1.1
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 0.3 * size
	p.initial_velocity_max = 0.9 * size
	p.gravity = Vector3(0, 0.15, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.5 * size
	p.scale_amount_max = 0.9 * size
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.3))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.6))
	fade.set_color(1, Color(color, 0.0))
	p.color_ramp = fade
	var puff := SphereMesh.new()
	puff.radius = 0.34
	puff.height = 0.5
	puff.radial_segments = 6
	puff.rings = 3
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = mat
	p.mesh = puff
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


## A blink of light where a blow lands: a bright ball that swells and fades in a fifth of a second.
static func flash(parent: Node, at: Vector3, color: Color) -> void:
	var ball := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.25
	s.height = 0.5
	ball.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = color
	ball.material_override = m
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ball)
	ball.global_position = at
	var t := ball.create_tween().set_parallel()
	t.tween_property(ball, "scale", Vector3.ONE * 2.2, 0.2).from(Vector3.ONE * 0.4)
	t.tween_property(m, "albedo_color:a", 0.0, 0.2).from(0.9)
	t.chain().tween_callback(ball.queue_free)


static func burst(parent: Node, at: Vector3, color: Color, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = 0.8
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -9.0, 0)
	# Chips of all sizes, tumbling as they fly.
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.7
	p.particle_flag_rotate_y = true
	p.angular_velocity_min = -720.0
	p.angular_velocity_max = 720.0
	p.angle_max = 360.0
	var chip := BoxMesh.new()
	chip.size = Vector3(0.08, 0.05, 0.06)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	chip.material = mat
	p.mesh = chip
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


## A jet of white vapour streaming back from a cracked suit: a running emitter the caller switches on
## and off (`emitting`) and strengthens (`initial_velocity_max`).
static func vapour() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 48
	p.lifetime = 1.2
	p.local_coords = false
	p.direction = Vector3(0, 0.35, -1)
	p.spread = 28.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, 0.4, 0)
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.scale_amount_min = 0.5
	p.scale_amount_max = 0.9
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.2))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.85, 0.92, 1.0, 0.85))
	fade.set_color(1, Color(0.95, 0.97, 1.0, 0.0))
	p.color_ramp = fade
	var puff := SphereMesh.new()
	puff.radius = 0.16
	puff.height = 0.28
	puff.radial_segments = 6
	puff.rings = 3
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = mat
	p.mesh = puff
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
