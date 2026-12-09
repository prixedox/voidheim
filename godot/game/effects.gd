## Small one-shot effects: chips and dust where a tool strikes rock, a spray where it opens a creature,
## sparks where it glances off armour.
class_name Effects
extends RefCounted

## How many particles each effect throws, by the graphics quality (main's `_apply_quality`): low halves
## them, high adds a quarter. Lights and rings are kept; only counts scale.
static var amount_scale := 1.0


## `n` particles at the current quality, never fewer than `least`.
static func count(n: int, least: int = 1) -> int:
	return maxi(least, roundi(n * amount_scale))


## A soft puff of dust that swells and fades: footsteps, landings. `size` scales it.
static func dust(parent: Node, at: Vector3, color: Color, size: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = count(5, 2)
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
	# v12 T2: every footstep makes one of these; the curve, mesh and material are shared, and the
	# colour ramp is kept per colour, instead of new resources each step.
	if _dust_grow == null:
		_dust_grow = Curve.new()
		_dust_grow.add_point(Vector2(0.0, 0.3))
		_dust_grow.add_point(Vector2(1.0, 1.0))
		_dust_puff = SphereMesh.new()
		_dust_puff.radius = 0.34
		_dust_puff.height = 0.5
		_dust_puff.radial_segments = 6
		_dust_puff.rings = 3
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dust_puff.material = mat
	p.scale_amount_curve = _dust_grow
	var fade: Gradient = _dust_fades.get(color)
	if fade == null:
		fade = Gradient.new()
		fade.set_color(0, Color(color, 0.6))
		fade.set_color(1, Color(color, 0.0))
		if _dust_fades.size() > 64:
			_dust_fades.clear()
		_dust_fades[color] = fade
	p.color_ramp = fade
	p.mesh = _dust_puff
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


static var _dust_grow: Curve
static var _dust_puff: SphereMesh
static var _dust_fades := {}


## A blink of light where a blow lands: a soft glow facing the camera that swells and fades in a tenth of
## a second, with a star of rays through it.
static func flash(parent: Node, at: Vector3, color: Color) -> void:
	var glow := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	glow.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = false
	m.albedo_texture = _glow_texture()
	m.albedo_color = color
	glow.material_override = m
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(glow)
	glow.global_position = at
	glow.rotation.z = randf() * TAU
	var t := glow.create_tween().set_parallel()
	t.tween_property(glow, "scale", Vector3.ONE * 1.6, 0.12).from(Vector3.ONE * 0.5).set_ease(Tween.EASE_OUT)
	t.tween_property(m, "albedo_color:a", 0.0, 0.14).from(1.0)
	t.chain().tween_callback(glow.queue_free)


static var _glow_tex: ImageTexture


## A soft white glow: bright core, falling off to nothing, crossed by four thin rays.
static func _glow_texture() -> ImageTexture:
	if _glow_tex != null:
		return _glow_tex
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var u := (x + 0.5) / 32.0 - 1.0
			var v := (y + 0.5) / 32.0 - 1.0
			var r := Vector2(u, v).length()
			var core := pow(maxf(0.0, 1.0 - r), 3.0)
			var rays := maxf(maxf(0.0, 1.0 - absf(u) * 14.0), maxf(0.0, 1.0 - absf(v) * 14.0)) * maxf(0.0, 1.0 - r) * 0.7
			var a := clampf(core + rays, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_glow_tex = ImageTexture.create_from_image(img)
	return _glow_tex


## A soft round puff: opaque middle fading to a ragged edge, for mist.
static func _puff_texture() -> ImageTexture:
	if _puff_tex != null:
		return _puff_tex
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var r := Vector2((x + 0.5) / 16.0 - 1.0, (y + 0.5) / 16.0 - 1.0).length()
			img.set_pixel(x, y, Color(1, 1, 1, pow(maxf(0.0, 1.0 - r), 1.6)))
	_puff_tex = ImageTexture.create_from_image(img)
	return _puff_tex


static var _puff_tex: ImageTexture


## A cloud of fine `color` mist bursting out from `at` and drifting as it thins.
static func mist(parent: Node, at: Vector3, color: Color, size: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = 8
	p.lifetime = 0.6
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 0.6 * size
	p.initial_velocity_max = 1.6 * size
	p.damping_min = 3.0
	p.damping_max = 5.0
	p.gravity = Vector3(0, -0.6, 0)
	p.scale_amount_min = 0.6 * size
	p.scale_amount_max = 1.1 * size
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.85))
	fade.set_color(1, Color(color, 0.0))
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = _puff_texture()
	q.material = mat
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


static func burst(parent: Node, at: Vector3, color: Color, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = count(amount)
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
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	p.mesh = _shard()
	p.material_override = mat
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


## A running column of `color` puffs rising from where it's put, reaching about `height` metres: steam,
## smoke, an eruption. The caller adds it and switches `emitting`.
static func plume(color: Color, height: float, amount: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 2.0
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 8.0
	p.initial_velocity_min = height * 0.45
	p.initial_velocity_max = height * 0.65
	p.damping_min = height * 0.1
	p.damping_max = height * 0.2
	p.gravity = Vector3(0, -1.0, 0)
	p.scale_amount_min = 0.6 + height * 0.1
	p.scale_amount_max = 1.2 + height * 0.2
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.3))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.7))
	fade.set_color(1, Color(color, 0.0))
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 0.8)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = _puff_texture()
	q.material = mat
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, height + 4.0, 8))
	return p


## v14 Y1: a falling pod's re-entry: a hot glow wrapped round its leading side ("Sheath", a billboard of
## the flash's glow) and a trail of dark smoke left hanging behind it in the world ("Smoke"). Set how hot
## with reentry_heat; aim the glow with aim_reentry.
static func reentry() -> Node3D:
	var root := Node3D.new()
	root.name = "Reentry"
	var sheath := MeshInstance3D.new()
	sheath.name = "Sheath"
	var q := QuadMesh.new()
	q.size = Vector2(16.0, 16.0)
	sheath.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = _glow_texture()
	m.albedo_color = Color(1.0, 0.62, 0.3)
	sheath.material_override = m
	sheath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sheath)
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.local_coords = false
	p.amount = count(180, 60)
	p.lifetime = 5.0
	p.direction = Vector3.UP
	p.spread = 30.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.2
	p.gravity = Vector3(0, 0.15, 0)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 3.2
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 2.6))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.32, 0.28, 0.26, 0.8))
	fade.set_color(1, Color(0.55, 0.53, 0.52, 0.0))
	p.color_ramp = fade
	var puff := QuadMesh.new()
	puff.size = Vector2(2.4, 2.4)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.vertex_color_use_as_albedo = true
	pm.albedo_texture = _puff_texture()
	puff.material = pm
	p.mesh = puff
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# It strings out along hundreds of metres of fall: never culled by the emitter's own box.
	p.visibility_aabb = AABB(Vector3(-400, -400, -400), Vector3(800, 800, 800))
	root.add_child(p)
	return root


## How hot a re-entry burns (Story.reentry_heat, 0 … 1): the glow's size and brightness, and whether it
## still smokes.
static func reentry_heat(r: Node3D, heat: float) -> void:
	var sheath := r.get_node("Sheath") as MeshInstance3D
	sheath.scale = Vector3.ONE * lerpf(0.45, 1.0, heat)
	(sheath.material_override as StandardMaterial3D).albedo_color = Color(1.0, lerpf(0.4, 0.75, heat), lerpf(0.15, 0.5, heat), heat)
	(r.get_node("Smoke") as CPUParticles3D).emitting = heat > 0.1


## Put the glow on the leading side of a pod falling along `dir`.
static func aim_reentry(r: Node3D, dir: Vector3) -> void:
	(r.get_node("Sheath") as Node3D).position = dir.normalized() * 1.6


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


## A jet's flame: a short tongue of hot puffs, white at the nozzle through gold to a fading red, with a
## warm light ("Glow") on it. A running emitter the caller places, points (`direction`, in world space, as
## it keeps an unturned basis) and switches with `burn`.
static func flame() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	# Hidden until first lit (v14 V5): never yet burnt, it drew a stray puff or two where it was made, green
	# and as big as a pilot (painted over by the colour pass until see-through things showed).
	p.visible = false
	p.amount = 24
	p.lifetime = 0.3
	p.local_coords = false
	p.direction = Vector3.DOWN
	p.spread = 9.0
	p.initial_velocity_min = 2.6
	p.initial_velocity_max = 5.0
	# Ragged: puffs live and fly unevenly, so the plume's edge tears and licks rather than standing as a column.
	p.lifetime_randomness = 0.45
	p.explosiveness = 0.1
	p.randomness = 0.6
	p.gravity = Vector3.ZERO
	p.damping_min = 5.0
	p.damping_max = 10.0
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.5
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -180.0
	p.angular_velocity_max = 180.0
	# Swells a little as it leaves the nozzle, then tapers to a point.
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 0.7))
	shrink.add_point(Vector2(0.2, 1.0))
	shrink.add_point(Vector2(1.0, 0.1))
	p.scale_amount_curve = shrink
	var heat := Gradient.new()
	heat.set_color(0, Color(1.0, 0.75, 0.3, 1.0))
	heat.set_color(1, Color(0.5, 0.06, 0.0, 0.0))
	heat.add_point(0.3, Color(1.0, 0.35, 0.04, 1.0))
	p.color_ramp = heat
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = _puff_texture()
	mat.disable_fog = true
	mat.vertex_color_is_srgb = true
	q.material = mat
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = Color(1.0, 0.6, 0.25)
	glow.light_energy = 2.5
	glow.omni_range = 4.0
	glow.visible = false
	p.add_child(glow)
	# A short white-blue core at the nozzle, inside the orange plume: hot at the root, cooling outward.
	var core := CPUParticles3D.new()
	core.name = "Core"
	core.emitting = false
	core.amount = 16
	core.lifetime = 0.12
	core.lifetime_randomness = 0.3
	core.local_coords = false
	core.direction = Vector3.DOWN
	core.spread = 3.0
	core.initial_velocity_min = 4.0
	core.initial_velocity_max = 5.0
	core.gravity = Vector3.ZERO
	core.scale_amount_min = 0.18
	core.scale_amount_max = 0.24
	var taper := Curve.new()
	taper.add_point(Vector2(0.0, 1.0))
	taper.add_point(Vector2(1.0, 0.2))
	core.scale_amount_curve = taper
	var white := Gradient.new()
	white.set_color(0, Color(0.85, 0.92, 1.0, 1.0))
	white.set_color(1, Color(1.0, 0.7, 0.3, 0.0))
	core.color_ramp = white
	core.mesh = q
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.visibility_aabb = p.visibility_aabb
	p.add_child(core)
	return p


## Light or put out a flame() and its glow.
static func burn(p: CPUParticles3D, on: bool) -> void:
	p.emitting = on
	if on:
		p.visible = true
	(p.get_node("Glow") as OmniLight3D).visible = on
	(p.get_node("Core") as CPUParticles3D).emitting = on


## A burning flame() pointed along `dir`, its glow flickering at `t` s (IdleMotion.flicker).
static func aim_flame(p: CPUParticles3D, dir: Vector3, t: float) -> void:
	var f := IdleMotion.flicker(t)
	p.direction = dir
	(p.get_node("Core") as CPUParticles3D).direction = dir
	(p.get_node("Glow") as OmniLight3D).light_energy = 2.5 * f
	(p.get_node("Glow") as OmniLight3D).omni_range = 4.0 * (0.85 + 0.15 * f)


## A creature opened by a blow: droplets of its `blood` spray out along `along` (the blow's direction) and
## fall, with a puff of mist. `amount` grows with the blow; `glow` makes it molten (Cinder's kinds).
static func wound(parent: Node, at: Vector3, along: Vector3, blood: Color, glow: bool, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = count(amount)
	p.lifetime = 0.9
	p.explosiveness = 0.95
	# Up and out over the body as well as along the blow, so it shows from behind the striker.
	p.direction = (along.normalized() * 0.6 + Vector3.UP).normalized()
	p.spread = 55.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -11.0, 0)
	# Each drop stretches along its flight, so the spray reads as streaks, not dots.
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.2))
	p.scale_amount_curve = shrink
	var drop := SphereMesh.new()
	drop.radius = 0.045
	drop.height = 0.3
	drop.radial_segments = 5
	drop.rings = 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = blood
	# Wet: glossy, catching the light.
	mat.roughness = 0.15
	mat.metallic_specular = 0.8
	if glow:
		mat.emission_enabled = true
		mat.emission = blood
		mat.emission_energy_multiplier = 3.0
	drop.material = mat
	p.mesh = drop
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.set_meta("effect", "wound")
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
	mist(parent, at, blood, 1.0 + amount * 0.04)


## A blow glancing off armour or a guard: bright streaks that fly back along `along` and bounce, and a
## blink of hot light.
static func sparks(parent: Node, at: Vector3, along: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = count(30, 8)
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.direction = (-along.normalized() + Vector3.UP * 0.6).normalized()
	p.spread = 65.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 10.0
	p.gravity = Vector3(0, -14.0, 0)
	p.particle_flag_align_y = true
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	var streak := SphereMesh.new()
	streak.radius = 0.022
	streak.height = 0.36
	streak.radial_segments = 4
	streak.rings = 2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.5)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.6, 0.2)
	mat.emission_energy_multiplier = 6.0
	streak.material = mat
	p.mesh = streak
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.set_meta("effect", "sparks")
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.35)
	light.omni_range = 3.5
	light.shadow_enabled = false
	parent.add_child(light)
	light.global_position = at
	var t := light.create_tween()
	t.tween_property(light, "light_energy", 0.0, 0.15).from(3.0)
	t.tween_callback(light.queue_free)
	flash(parent, at, Color(1.0, 0.9, 0.7))


## A ring of `color` racing out over the ground from `at` to `radius` metres and fading: a meteor's blast,
## a big body falling, a block bursting. Flat, additive, no light, so it costs one quad.
static func shockwave(parent: Node, at: Vector3, color: Color, radius: float) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 4
	ring.mesh = torus
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(color, 0.8)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.set_meta("effect", "shockwave")
	parent.add_child(ring)
	ring.global_position = at + Vector3(0, 0.15, 0)
	ring.scale = Vector3(0.3, 0.05, 0.3)
	var t := ring.create_tween().set_parallel()
	t.tween_property(ring, "scale", Vector3(radius, 0.25, radius), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(m, "albedo_color:a", 0.0, 0.45).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(ring.queue_free)


## Motes of `color` light rising slowly from `at` and winking out: a creature's last breath leaving it,
## the sparkle over something taken into the pack (`amount` small).
static func motes(parent: Node, at: Vector3, color: Color, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = count(amount, 3)
	p.lifetime = 1.4
	p.explosiveness = 0.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0, 0.4, 0)
	p.damping_min = 0.5
	p.damping_max = 1.0
	var fade := Gradient.new()
	fade.set_color(0, Color(color.lightened(0.4), 1.0))
	fade.set_color(1, Color(color, 0.0))
	p.color_ramp = fade
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.1))
	p.scale_amount_curve = shrink
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _glow_texture()
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.set_meta("effect", "motes")
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


## A pickup's glint: a quick blink and a few motes of `color` over where it was taken.
static func glint(parent: Node, at: Vector3, color: Color) -> void:
	flash(parent, at, color.lightened(0.5))
	motes(parent, at, color, 6)


## A thruster's smoke trail in air: grey puffs left behind in the world (not the nozzle's frame) that
## swell and thin. The caller parents it to the nozzle and switches `emitting` with the flame.
static func trail() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.local_coords = false
	p.amount = count(24, 6)
	p.lifetime = 1.6
	p.direction = Vector3.DOWN
	p.spread = 12.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, 0.6, 0)
	p.damping_min = 2.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 1.6))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.75, 0.72, 0.7, 0.35))
	fade.set_color(1, Color(0.6, 0.6, 0.62, 0.0))
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _puff_texture()
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.set_meta("effect", "trail")
	return p


static var _shard_mesh: ArrayMesh


## A rough, flat-faced rock flake (an uneven double pyramid), shared by every burst.
static func _shard() -> ArrayMesh:
	if _shard_mesh != null:
		return _shard_mesh
	var top := Vector3(0.01, 0.045, -0.005)
	var bottom := Vector3(-0.008, -0.03, 0.01)
	var ring: Array[Vector3] = [Vector3(0.06, 0.0, 0.0), Vector3(0.015, 0.008, 0.045), Vector3(-0.05, -0.005, 0.02), Vector3(-0.03, 0.004, -0.04), Vector3(0.025, -0.006, -0.05)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		for v: Vector3 in [top, b, a, bottom, a, b]:
			st.add_vertex(v)
	st.generate_normals()
	_shard_mesh = st.commit()
	return _shard_mesh

