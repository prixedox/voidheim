## Something always in the air around you on worlds that have it: embers drifting up on Cinder, snow
## sifting down on Rime, dust hanging in the Belt's void. A box of particles that follows the camera; nothing on Outhold.
class_name Motes
extends GPUParticles3D


## Set up for a world's ground kind ("lava", "frost" or anything else for none).
func configure(ground: String) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(18, 6, 18)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 4.0
	# Tiny spheres rather than quads: up close a flake or an ember stays round.
	var dot := SphereMesh.new()
	dot.radial_segments = 6
	dot.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	match ground:
		"lava":
			# Embers: small, hot and rising, flickering out.
			amount = 220
			lifetime = 5.0
			pm.direction = Vector3.UP
			pm.spread = 25.0
			pm.initial_velocity_min = 0.4
			pm.initial_velocity_max = 1.4
			pm.gravity = Vector3(0.2, 0.25, 0.0)
			dot.radius = 0.035
			dot.height = 0.07
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			var fade := Gradient.new()
			fade.set_color(0, Color(1.0, 0.55, 0.15, 1.0))
			fade.set_color(1, Color(1.0, 0.15, 0.02, 0.0))
			var ramp := GradientTexture1D.new()
			ramp.gradient = fade
			pm.color_ramp = ramp
		"frost":
			# Snow: soft flakes sifting down, swaying.
			amount = 600
			lifetime = 8.0
			pm.direction = Vector3.DOWN
			pm.spread = 10.0
			pm.initial_velocity_min = 0.6
			pm.initial_velocity_max = 1.2
			pm.gravity = Vector3(0.3, -0.4, 0.1)
			dot.radius = 0.03
			dot.height = 0.06
			pm.color = Color(0.95, 0.97, 1.0, 0.8)
		"spore":
			# Spores: pale green-gold specks hanging in the air, drifting slowly up and round, glowing faintly.
			amount = 420
			lifetime = 9.0
			pm.direction = Vector3.UP
			pm.spread = 60.0
			pm.initial_velocity_min = 0.05
			pm.initial_velocity_max = 0.25
			pm.gravity = Vector3(0.1, 0.05, 0.05)
			dot.radius = 0.02
			dot.height = 0.04
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			var glow := Gradient.new()
			glow.set_color(0, Color(0.7, 1.0, 0.6, 0.0))
			glow.add_point(0.3, Color(0.7, 1.0, 0.6, 0.7))
			glow.set_color(glow.get_point_count() - 1, Color(0.9, 0.8, 0.4, 0.0))
			var spore_ramp := GradientTexture1D.new()
			spore_ramp.gradient = glow
			pm.color_ramp = spore_ramp
		"shard":
			# The Belt: fine grey dust hanging in the void, lit by the sun, barely drifting.
			amount = 300
			lifetime = 12.0
			pm.direction = Vector3(1, 0.2, 0)
			pm.spread = 180.0
			pm.initial_velocity_min = 0.02
			pm.initial_velocity_max = 0.15
			pm.gravity = Vector3.ZERO
			dot.radius = 0.018
			dot.height = 0.036
			var drift := Gradient.new()
			drift.set_color(0, Color(0.8, 0.78, 0.72, 0.0))
			drift.add_point(0.4, Color(0.8, 0.78, 0.72, 0.55))
			drift.set_color(drift.get_point_count() - 1, Color(0.7, 0.7, 0.72, 0.0))
			var dust_ramp := GradientTexture1D.new()
			dust_ramp.gradient = drift
			pm.color_ramp = dust_ramp
		_:
			emitting = false
			return
	visibility_aabb = AABB(Vector3(-25, -15, -25), Vector3(50, 30, 50))
	process_material = pm
	dot.material = m
	draw_pass_1 = dot
	emitting = true


func follow(focus: Vector3) -> void:
	position = focus + Vector3(0, 3, 0)
