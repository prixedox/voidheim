## v12 weather you can see: what each world's storm and rain look like around the camera, on top of the
## plain rain streaks (VoidRain) and dust grit (DustStorm). Driven by VoidWeather each frame from Main:
## Outhold's storms drive sheets of sand low over the ground in gusts; Cinder's are ash falling thick with
## showers of embers; Rime's are blizzards of snow driven sideways; the Belt's are micro-meteors streaking
## past (and a few glints any time). Rain rings the puddles at your feet and lights the clouds far off.
## Particle counts scale with the graphics quality. Looks only: nothing here is shared or saved.
class_name WeatherFx
extends Node3D

## A distant flash lit the sky: Main plays the thunder after it, `delay` seconds later.
signal flashed(delay: float)

## The storm kind this world gets (VoidWeather.storm_kind).
var kind := "dust"
## Particle share for the graphics quality: low keeps about a third.
var density := 1.0
## The quality last set (it may come before configure).
var _level := "high"

var _sand: GPUParticles3D
var _ash: GPUParticles3D
var _embers: GPUParticles3D
var _snow: GPUParticles3D
var _meteors: GPUParticles3D
var _ripples: GPUParticles3D
var _flash: DirectionalLight3D
var _flash_left := 0.0
## v12 T3: 1 for full lightning flashes; the "reduce flashes" setting dims them and stops the blink.
var flash_scale := 1.0
var _next_flash := 0.0
var _rng := RandomNumberGenerator.new()
## Each emitter's full count, so density can scale it.
var _full := {}


## Set up for a world: its ground ("lava", "frost", "shard", "spore", "" …) and whether it is the void.
func configure(ground: String, void_body: bool) -> void:
	kind = VoidWeather.storm_kind(ground, void_body)
	_rng.randomize()
	match kind:
		"dust":
			_sand = _sheets()
		"ash":
			_ash = _flakes(Color(0.42, 0.4, 0.4, 0.85), 1400, 0.05, Vector3(0.6, -1.0, 0.2), 1.2, 2.6)
			_embers = _ember_shower()
		"blizzard":
			_snow = _blizzard()
		"meteor":
			_meteors = _streaks()
	_ripples = _rings()
	_flash = DirectionalLight3D.new()
	_flash.light_color = Color(0.8, 0.86, 1.0)
	_flash.light_energy = 0.0
	_flash.shadow_enabled = false
	_flash.rotation = Vector3(-1.2, 0.4, 0.0)
	_flash.visible = false
	add_child(_flash)
	set_quality(_level)


## Graphics quality ("low", "medium", "high"): how many particles each emitter keeps.
func set_quality(level: String) -> void:
	_level = level
	density = {"low": 0.35, "medium": 0.7}.get(level, 1.0)
	for p: GPUParticles3D in _full:
		p.amount = maxi(8, int(_full[p] * density))


## Each frame: the camera, the ground height under it, the storm's strength (0 … 1), the rain's, the sky
## clock and whether the pilot is under a roof (no puddles indoors).
func follow(focus: Vector3, ground_y: float, storm: float, wet: float, time: float, sheltered: bool, delta: float) -> void:
	var gust := VoidWeather.gust(time)
	if _sand != null:
		# Sheets ride the ground: kept a metre over it however high the camera is.
		_sand.position = Vector3(focus.x, ground_y + 1.0, focus.z)
		_drive(_sand, storm * (0.45 + 0.55 * gust))
		_sand.speed_scale = 0.8 + 0.9 * gust
	if _ash != null:
		_ash.position = focus + Vector3(0, 8, 0)
		_drive(_ash, maxf(storm, 0.08))
		_embers.position = focus + Vector3(0, 12, 0)
		# Embers come in showers on the gusts.
		_drive(_embers, storm * smoothstep(0.55, 0.85, gust))
	if _snow != null:
		_snow.position = focus + Vector3(0, 4, 0)
		_drive(_snow, storm)
		_snow.speed_scale = 0.9 + 0.6 * gust
	if _meteors != null:
		_meteors.position = focus + Vector3(0, 60, 0)
		# A few glints always; a storm window is a shower.
		_drive(_meteors, maxf(0.06, storm))
	_ripples.position = Vector3(focus.x, ground_y + 0.04, focus.z)
	_drive(_ripples, 0.0 if sheltered else wet)
	_update_flash(wet, delta)


func _drive(p: GPUParticles3D, strength: float) -> void:
	p.emitting = strength > 0.03
	p.amount_ratio = clampf(strength, 0.0, 1.0)


## Far lightning in heavy rain: the clouds blink, once or twice, and thunder follows by the distance.
func _update_flash(wet: float, delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		var blink := 1.0 if fmod(_flash_left, 0.18) > 0.08 or flash_scale < 1.0 else 0.25
		_flash.light_energy = 2.2 * flash_scale * blink * clampf(_flash_left / 0.35, 0.0, 1.0)
		_flash.visible = _flash_left > 0.0
		return
	var gap := VoidWeather.flash_gap(wet)
	if gap == INF:
		_next_flash = 0.0
		return
	if _next_flash <= 0.0:
		_next_flash = gap * _rng.randf_range(0.5, 1.5)
	_next_flash -= delta
	if _next_flash <= 0.0:
		_flash_left = _rng.randf_range(0.25, 0.5)
		_flash.rotation = Vector3(-_rng.randf_range(0.5, 1.2), _rng.randf() * TAU, 0.0)
		_flash.visible = true
		flashed.emit(_rng.randf_range(0.8, 4.0))


func _emitter(count: int, life: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.preprocess = life
	p.emitting = false
	_full[p] = count
	add_child(p)
	return p


func _unshaded(color: Color, additive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


## A soft-edged blob texture (white, alpha falling off from the middle).
func _soft(width: int = 64, height: int = 64) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = width
	t.height = height
	return t


## Outhold: wide, low, soft sheets of sand blown along the ground, faster and thicker on the gusts.
func _sheets() -> GPUParticles3D:
	var p := _emitter(160, 2.2)
	p.visibility_aabb = AABB(Vector3(-40, -4, -40), Vector3(80, 10, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(30, 0.8, 30)
	pm.direction = Vector3(1, 0.02, 0.35)
	pm.spread = 6.0
	pm.initial_velocity_min = 10.0
	pm.initial_velocity_max = 16.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.7
	pm.scale_max = 1.6
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.3, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	p.process_material = pm
	var sheet := QuadMesh.new()
	sheet.size = Vector2(7.0, 1.6)
	var m := _unshaded(Color(0.74, 0.58, 0.42, 0.35))
	m.albedo_texture = _soft(128, 32)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	sheet.material = m
	p.draw_pass_1 = sheet
	return p


## Falling flakes (Cinder's ash): `drift` is where the wind carries them.
func _flakes(color: Color, count: int, size: float, drift: Vector3, speed_min: float, speed_max: float) -> GPUParticles3D:
	var p := _emitter(count, 3.0)
	p.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24, 8, 24)
	pm.direction = drift.normalized()
	pm.spread = 12.0
	pm.initial_velocity_min = speed_min
	pm.initial_velocity_max = speed_max
	pm.gravity = Vector3(0, -0.6, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.2
	pm.turbulence_noise_scale = 3.0
	pm.scale_min = 0.6
	pm.scale_max = 1.5
	p.process_material = pm
	var flake := QuadMesh.new()
	flake.size = Vector2(size, size) * 2.0
	var m := _unshaded(color)
	m.albedo_texture = _soft()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flake.material = m
	p.draw_pass_1 = flake
	return p


## Rime: snow driven sideways in streaks, close round the camera (v14 W3). Round white flakes 24 m out were
## white on the whiteout and lost in its fog: these are drawn out along their flight, packed near, kept out
## of the fog, and each has a cool grey rim, so the wind reads against the white; those right at the lens
## fade.
const BLIZZARD_BOX := Vector3(10, 5, 10)
const BLIZZARD_STREAK := Vector2(0.025, 0.5)


func _blizzard() -> GPUParticles3D:
	var p := _emitter(2600, 1.4)
	p.visibility_aabb = AABB(Vector3(-20, -12, -20), Vector3(40, 24, 40))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = BLIZZARD_BOX
	# Upwind of the camera, so the streaks fly through the view, not away from it.
	pm.emission_shape_offset = Vector3(-6, 0, -2)
	pm.direction = Vector3(1.0, -0.35, 0.3).normalized()
	pm.spread = 10.0
	pm.initial_velocity_min = 9.0
	pm.initial_velocity_max = 15.0
	pm.gravity = Vector3(0, -0.6, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 3.0
	pm.particle_flag_align_y = true
	pm.scale_min = 0.7
	pm.scale_max = 1.4
	p.process_material = pm
	var streak := QuadMesh.new()
	streak.size = BLIZZARD_STREAK
	var m := _unshaded(Color(1, 1, 1, 0.95))
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.add_point(0.45, Color(0.93, 0.96, 1.0, 0.95))
	g.add_point(0.75, Color(0.42, 0.48, 0.58, 0.7))
	g.set_color(g.get_point_count() - 1, Color(0.42, 0.48, 0.58, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 16
	t.height = 64
	m.albedo_texture = t
	m.disable_fog = true
	# The few that pass right by the lens would fill it as blades: they fade out inside 3 m.
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.0
	m.distance_fade_max_distance = 3.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	streak.material = m
	p.draw_pass_1 = streak
	return p


## Cinder: glowing embers raining down with the gusts, cooling from yellow to dark red as they fall.
func _ember_shower() -> GPUParticles3D:
	var p := _emitter(360, 2.6)
	p.visibility_aabb = AABB(Vector3(-30, -25, -30), Vector3(60, 40, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20, 2, 20)
	pm.direction = Vector3(0.4, -1, 0.1)
	pm.spread = 18.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 7.0
	pm.gravity = Vector3(0, -4.0, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	var cool := Gradient.new()
	cool.set_color(0, Color(1.0, 0.85, 0.35, 1.0))
	cool.add_point(0.5, Color(1.0, 0.4, 0.08, 0.9))
	cool.set_color(cool.get_point_count() - 1, Color(0.4, 0.05, 0.0, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = cool
	pm.color_ramp = ramp
	p.process_material = pm
	var spark := QuadMesh.new()
	spark.size = Vector2(0.09, 0.09)
	var m := _unshaded(Color(1, 1, 1, 1), true)
	m.albedo_texture = _soft()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spark.material = m
	p.draw_pass_1 = spark
	return p


## The Belt: bright streaks crossing the black sky high overhead, each lined up with its flight.
func _streaks() -> GPUParticles3D:
	var p := _emitter(90, 0.7)
	p.visibility_aabb = AABB(Vector3(-200, -80, -200), Vector3(400, 160, 400))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(160, 30, 160)
	pm.direction = Vector3(0.7, -0.5, 0.3)
	pm.spread = 25.0
	pm.initial_velocity_min = 120.0
	pm.initial_velocity_max = 220.0
	pm.gravity = Vector3.ZERO
	pm.particle_flag_align_y = true
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.95, 0.85, 0.0))
	fade.add_point(0.2, Color(1.0, 0.95, 0.85, 1.0))
	fade.set_color(fade.get_point_count() - 1, Color(0.6, 0.7, 1.0, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	p.process_material = pm
	var streak := QuadMesh.new()
	streak.size = Vector2(0.35, 9.0)
	var m := _unshaded(Color(1, 1, 1, 1), true)
	m.albedo_texture = _soft(16, 128)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	streak.material = m
	p.draw_pass_1 = streak
	return p


## Rain: rings spreading on the ground at your feet, each fading as it grows.
func _rings() -> GPUParticles3D:
	var p := _emitter(220, 0.8)
	p.preprocess = 0.0
	p.visibility_aabb = AABB(Vector3(-15, -3, -15), Vector3(30, 6, 30))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(10, 0.0, 10)
	pm.direction = Vector3.UP
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.0
	pm.gravity = Vector3.ZERO
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.15))
	grow.add_point(Vector2(1, 1.0))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	pm.scale_curve = grow_tex
	var fade := Gradient.new()
	fade.set_color(0, Color(0.85, 0.9, 1.0, 0.7))
	fade.set_color(1, Color(0.85, 0.9, 1.0, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	p.process_material = pm
	var ring := PlaneMesh.new()
	ring.size = Vector2(0.6, 0.6)
	var m := _unshaded(Color(1, 1, 1, 1))
	# A thin bright ring: transparent middle, bright band, transparent edge.
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.add_point(0.72, Color(1, 1, 1, 0))
	g.add_point(0.86, Color(1, 1, 1, 1))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = t
	ring.material = m
	p.draw_pass_1 = ring
	return p
