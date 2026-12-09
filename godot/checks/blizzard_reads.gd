## v14 W3: Rime's blizzard reads against its whiteout. The snow is drawn as streaks along its flight (not
## round flakes), packed close round the camera (not 24 m out in the fog), out of the fog itself and with a
## grey rim; a storm drives it.
extends RefCounted


func run(main: Node) -> String:
	var fx := WeatherFx.new()
	main.add_child(fx)
	fx.configure("frost", false)
	if fx.kind != "blizzard":
		return "frost ground storms as %s, not a blizzard" % fx.kind
	var snow: GPUParticles3D = fx.get("_snow")
	if snow == null:
		return "a blizzard has no snow"
	var pm := snow.process_material as ParticleProcessMaterial
	var mesh := snow.draw_pass_1 as QuadMesh
	var m := mesh.material as StandardMaterial3D
	if not pm.particle_flag_align_y or mesh.size.y < mesh.size.x * 8.0:
		return "the snow isn't streaks along its flight (aligned %s, %s)" % [pm.particle_flag_align_y, mesh.size]
	if maxf(pm.emission_box_extents.x, pm.emission_box_extents.z) > 12.0:
		return "the snow starts up to %s m out, lost in the fog" % pm.emission_box_extents
	if not m.disable_fog:
		return "the fog washes the snow out"
	var rim := (m.albedo_texture as GradientTexture2D).gradient.sample(0.8)
	if rim.get_luminance() > 0.7:
		return "the streaks have no darker rim to stand out on white (%s)" % rim
	fx.follow(Vector3.ZERO, 0.0, 1.0, 0.0, 0.0, false, 0.1)
	if not snow.emitting or snow.amount_ratio < 0.99:
		return "a full storm doesn't drive the snow (emitting %s, %s)" % [snow.emitting, snow.amount_ratio]
	fx.queue_free()
	return ""
