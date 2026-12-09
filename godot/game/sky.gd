## Sun, sky and the day: the sun crosses once per DAY_SECONDS. The sky is the thin, dusty air of a dead
## moon; terraforming will thicken it later.
class_name SkyCycle
extends Node3D

const DAY_SECONDS := 1200.0
## Dusk, as a share of the day: the last 84 s of a 20-minute day before sunset.
const DUSK := 0.07

## Seconds since the first dawn; time of day is its fraction of a day.
var time := DAY_SECONDS * 0.3
## The body whose day this is (set_body): its night rule (SolarSystem.night) sets the sun's path.
var body := "outhold"
var sun := DirectionalLight3D.new()
## By night the gas giant and the stars light the ground: a dim cool light from high in the sky.
var night_light := DirectionalLight3D.new()
var environment := Environment.new()
## How far into a cave's dark the view is (0 out in the open … 1 deep in, RegionFeatures.cave_dark); the
## sky's ambient light and the night light fade with it toward the cave's black, eased.
var shade := 0.0
var _shade := 0.0
var _sky_material := ShaderMaterial.new()
## The sky's colours, eased toward the air's (see set_atmosphere); the shader gets them every frame.
var _top := Color(0.10, 0.11, 0.16)
var _horizon := Color(0.74, 0.62, 0.52)
## The other worlds in this one's sky: [[angle offset along the sun's path, tilt, apparent radius, colour]].
var _worlds: Array = []
## Each world's colour grade: per-channel curves from shadow to highlight, so the dead moon reads cold
## grey-ochre, Cinder smoky red and Rime blue-white even in the same light.
const GRADES := {
	"outhold": [Color(0.04, 0.045, 0.06), Color(0.5, 0.47, 0.42), Color(1.0, 0.97, 0.9)],
	"cinder": [Color(0.07, 0.025, 0.02), Color(0.54, 0.44, 0.37), Color(1.0, 0.94, 0.86)],
	"rime": [Color(0.02, 0.04, 0.08), Color(0.42, 0.5, 0.6), Color(0.93, 0.98, 1.0)],
	"verdance": [Color(0.03, 0.05, 0.04), Color(0.4, 0.5, 0.42), Color(0.95, 1.0, 0.9)],
	"shard_belt": [Color(0.02, 0.025, 0.04), Color(0.42, 0.44, 0.5), Color(0.95, 0.96, 1.0)],
}
## Each world's own air, laid over what terraforming made of it (see set_atmosphere): {top, horizon (sky
## colours it leans toward), lean (how far, 0 … 1), fog (least haze), sun (the sunlight's tint), glow (a light
## low in its sky by night), haze (forward scatter round the sun)}. Outhold's air is all terraforming's.
const WORLD_AIR := {
	"outhold": {"top": Color(0.10, 0.11, 0.16), "horizon": Color(0.74, 0.62, 0.52), "lean": 0.0, "fog": 0.0, "sun": Color(1, 1, 1), "glow": Color(0, 0, 0), "haze": 0.3},
	"cinder": {"top": Color(0.16, 0.07, 0.05), "horizon": Color(0.78, 0.46, 0.28), "lean": 0.75, "fog": 0.0024, "sun": Color(1.0, 0.88, 0.76), "glow": Color(1.0, 0.28, 0.06), "haze": 0.6},
	"rime": {"top": Color(0.2, 0.32, 0.55), "horizon": Color(0.82, 0.9, 0.98), "lean": 0.7, "fog": 0.0018, "sun": Color(0.92, 0.96, 1.0), "glow": Color(0.3, 0.5, 0.8), "haze": 0.5},
	"verdance": {"top": Color(0.1, 0.28, 0.32), "horizon": Color(0.6, 0.78, 0.62), "lean": 0.7, "fog": 0.0034, "sun": Color(1.0, 0.97, 0.85), "glow": Color(0.2, 0.7, 0.5), "haze": 0.6},
	"shard_belt": {"top": Color(0.0, 0.0, 0.01), "horizon": Color(0.05, 0.05, 0.08), "lean": 0.0, "fog": 0.0, "sun": Color(1.0, 0.98, 0.95), "glow": Color(0.5, 0.45, 0.4), "haze": 0.0},
}
## Fog this much thicker below the basin level, thinning out over the ten metres above it.
const BASIN_FOG := 0.035
const WORLD_LOOKS := {"outhold": [0.0, 0.3, 0.03, Color(0.72, 0.66, 0.6)], "cinder": [2.1, 0.18, 0.04, Color(0.95, 0.5, 0.3)], "rime": [4.0, 0.42, 0.024, Color(0.75, 0.86, 1.0)], "verdance": [5.2, 0.24, 0.035, Color(0.55, 0.85, 0.6)], "shard_belt": [3.1, 0.5, 0.02, Color(0.6, 0.6, 0.65)]}


func _ready() -> void:
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# Low sun on 1.5 m ground cells: enough bias that the ground does not shadow itself in a grid.
	sun.shadow_bias = 0.2
	sun.shadow_normal_bias = 5.0
	add_child(sun)
	night_light.light_color = Color(0.6, 0.7, 1.0)
	night_light.shadow_enabled = false
	night_light.rotation = Vector3(-1.1, 0.6, 0.0)
	add_child(night_light)
	_sky_material.shader = preload("res://game/sky.gdshader")
	var godot_sky := Sky.new()
	godot_sky.sky_material = _sky_material
	# The sky changes every frame with the sun. Real-time radiance is forced to 256 px and cost ~9 ms a
	# frame on the UHD 620 (docs/perf/10.1.json); incremental spreads a small map over frames instead.
	godot_sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	godot_sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.background_mode = Environment.BG_SKY
	environment.sky = godot_sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.72, 0.6, 0.5)
	environment.fog_density = 0.0016
	environment.fog_sky_affect = 0.4
	environment.fog_height_density = BASIN_FOG
	environment.volumetric_fog_density = 0.006
	environment.volumetric_fog_length = 140.0
	environment.volumetric_fog_anisotropy = 0.5
	environment.ssao_radius = 1.6
	environment.ssao_intensity = 1.8
	environment.ssao_power = 1.4
	environment.ssao_light_affect = 0.15
	environment.ssil_radius = 4.0
	environment.ssil_intensity = 0.8
	environment.glow_intensity = 0.7
	environment.glow_strength = 0.9
	environment.glow_bloom = 0.04
	environment.glow_hdr_threshold = 1.1
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# A touch more contrast and colour than the tonemapper leaves.
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.12
	environment.adjustment_saturation = 1.2
	environment.tonemap_exposure = 0.92
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)


## The worlds seen from `body`: every other landable one; and the body's colour grade.
func set_body(on: String) -> void:
	body = on
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray(GRADES[on])
	var curve := GradientTexture1D.new()
	curve.gradient = g
	environment.adjustment_color_correction = curve
	var look: Dictionary = WORLD_AIR.get(on, WORLD_AIR.outhold)
	_sky_material.set_shader_parameter("horizon_glow", look.glow)
	_sky_material.set_shader_parameter("glow_amount", 0.25 if on == "shard_belt" else (0.3 if on == "cinder" else 0.15))
	_sky_material.set_shader_parameter("haze", look.haze)
	_worlds = []
	for id: String in WORLD_LOOKS:
		if id != on:
			_worlds.append(WORLD_LOOKS[id])


## The look the graphics level decides (GraphicsQuality.level): glow, and more shadow splits on higher levels.
## GraphicsQuality.apply sets the rest. The low-poly style (docs/art-direction.md) keeps shadows hard-edged
## and the haze plain distance fog at every level, so `volumetric` and soft shadows no longer change the look.
func set_look(glow: bool, _volumetric: bool, soft_shadows: bool) -> void:
	environment.volumetric_fog_enabled = false
	environment.glow_enabled = glow
	sun.light_angular_distance = 0.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if soft_shadows else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS


## The planet's air as terraforming has made it (see Terraform.atmosphere): colours and haze ease toward
## it, so a stage change sweeps across the sky over a few seconds.
var _air := Terraform.atmosphere({})
var _overcast := 0.0


func set_atmosphere(air: Dictionary) -> void:
	_air = air
	var look: Dictionary = WORLD_AIR.get(body, WORLD_AIR.outhold)
	if float(look.lean) > 0.0:
		_air = air.duplicate()
		_air.sky_top = (air.sky_top as Color).lerp(look.top, look.lean)
		_air.sky_horizon = (air.sky_horizon as Color).lerp(look.horizon, look.lean)
		_air.fog_density = maxf(float(air.fog_density), look.fog)


## Where the basins lie (the height fog pools below it, m).
func set_basin_level(y: float) -> void:
	environment.fog_height = y


## Jump straight to the current air (loading, screenshots), without the slow sweep.
func snap_atmosphere() -> void:
	_top = _air.sky_top
	_horizon = _air.sky_horizon
	environment.fog_density = _air.fog_density
	_overcast = float(_air.get("overcast", 0.0))


## 0 at night … 1 in full day.
## The world's Heat, which shortens a thawing world's long nights (set by the world).
var heat := 0.0


func daylight() -> float:
	return daylight_at(time, body, heat)


## How light it is on `on` at `t` seconds since the first dawn, 0 (night) … 1. A world whose sun runs
## lower (SolarSystem.night) has longer nights.
static func daylight_at(t: float, on: String, heat: float = 0.0) -> float:
	var angle := (fmod(t, DAY_SECONDS) / DAY_SECONDS - 0.25) * TAU
	return clampf((sin(angle) - float(SolarSystem.night(on, heat).drop)) * 4.0 + 0.2, 0.0, 1.0)


## Whether `t` seconds since the first dawn falls in the last stretch of daylight before the sun sets
## (DUSK of a day long), the warning time before the night.
static func is_dusk(t: float) -> bool:
	var f := fmod(t, DAY_SECONDS) / DAY_SECONDS
	return f >= 0.75 - DUSK and f < 0.75


## 0 at midnight … 0.5 at noon.
func day_fraction() -> float:
	return fmod(time, DAY_SECONDS) / DAY_SECONDS


func _process(delta: float) -> void:
	time += delta
	var angle := (day_fraction() - 0.25) * TAU
	# The sun rises in the east (+x), crosses high to the south, and sets in the west.
	var night := SolarSystem.night(body, heat)
	var dir := Vector3(cos(angle), sin(angle) - float(night.drop), -0.35).normalized()
	sun.look_at_from_position(Vector3.ZERO, -dir, Vector3.UP)
	var daylight := clampf(dir.y * 4.0 + 0.2, 0.0, 1.0)
	# Under rain clouds the sun goes dim and shadows soften to almost nothing.
	_overcast = lerpf(_overcast, float(_air.get("overcast", 0.0)), minf(1.0, delta * 0.5))
	sun.light_energy = 1.6 * daylight * (1.0 - 0.7 * _overcast)
	sun.light_color = Color(1.0, 0.86, 0.7).lerp(Color(1.0, 0.97, 0.92), clampf(dir.y * 2.0, 0.0, 1.0)) * (WORLD_AIR.get(body, WORLD_AIR.outhold).sun as Color)
	# By night the sky gives no light; a dim blue starlight takes over so the ground still reads.
	environment.ambient_light_color = Color(0.3, 0.36, 0.55)
	environment.ambient_light_sky_contribution = 0.35 + 0.65 * daylight
	_shade = move_toward(_shade, shade, delta * 0.8)
	environment.ambient_light_energy = lerpf(0.55 * float(night.glow), 0.65, daylight) * (1.0 - 0.94 * _shade)
	night_light.light_energy = 0.35 * float(night.glow) * (1.0 - daylight) * (1.0 - 0.6 * _overcast) * (1.0 - _shade)
	night_light.visible = daylight < 0.98
	var k := minf(1.0, delta * 0.5)
	_top = _top.lerp(_air.sky_top, k)
	_horizon = _horizon.lerp(_air.sky_horizon, k)
	# Night darkens the whole sky toward deep blue-black; the haze darkens with it.
	var dark := 0.06 + 0.94 * daylight
	var night_tint := Color(0.03, 0.04, 0.08)
	_sky_material.set_shader_parameter("sky_top", night_tint.lerp(_top, dark))
	_sky_material.set_shader_parameter("sky_horizon", night_tint.lerp(_horizon, dark))
	_sky_material.set_shader_parameter("ground_horizon", night_tint.lerp(_horizon.darkened(0.3), dark))
	_sky_material.set_shader_parameter("ground_bottom", Color(0.12, 0.1, 0.1) * dark)
	_sky_material.set_shader_parameter("night", 1.0 - smoothstep(0.0, 0.5, daylight))
	environment.fog_light_color = night_tint.lerp(_horizon, dark)
	environment.volumetric_fog_albedo = environment.fog_light_color.lightened(0.3)
	environment.fog_density = lerpf(environment.fog_density, _air.fog_density, k)
	# The other worlds ride across the sky along the sun's path, each at its own place on it.
	var dirs := PackedVector3Array()
	var sizes := PackedFloat32Array()
	var colors := PackedColorArray()
	for w: Array in _worlds.slice(0, 4):
		var a := angle + float(w[0])
		dirs.append(Vector3(cos(a), sin(a), -float(w[1])).normalized())
		sizes.append(float(w[2]))
		colors.append(w[3])
	while dirs.size() < 4:
		dirs.append(Vector3.DOWN)
		sizes.append(0.0)
		colors.append(Color.BLACK)
	_sky_material.set_shader_parameter("world_dir", dirs)
	_sky_material.set_shader_parameter("world_size", sizes)
	_sky_material.set_shader_parameter("world_color", colors)
