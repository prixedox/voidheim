## Sun, sky and the day: the sun crosses once per DAY_SECONDS. The sky is the thin, dusty air of a dead
## moon; terraforming will thicken it later.
class_name SkyCycle
extends Node3D

const DAY_SECONDS := 1200.0

## Seconds since the first dawn; time of day is its fraction of a day.
var time := DAY_SECONDS * 0.3
var sun := DirectionalLight3D.new()
var environment := Environment.new()
var _sky_material := ProceduralSkyMaterial.new()


func _ready() -> void:
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# Low sun on 1.5 m ground cells: enough bias that the ground does not shadow itself in a grid.
	sun.shadow_bias = 0.2
	sun.shadow_normal_bias = 5.0
	add_child(sun)
	_sky_material.sky_top_color = Color(0.10, 0.11, 0.16)
	_sky_material.sky_horizon_color = Color(0.74, 0.62, 0.52)
	_sky_material.ground_horizon_color = Color(0.5, 0.42, 0.36)
	_sky_material.ground_bottom_color = Color(0.12, 0.1, 0.1)
	_sky_material.sun_angle_max = 8.0
	var godot_sky := Sky.new()
	godot_sky.sky_material = _sky_material
	# The sky changes every frame with the sun; a small real-time radiance map keeps that cheap.
	godot_sky.process_mode = Sky.PROCESS_MODE_REALTIME
	godot_sky.radiance_size = Sky.RADIANCE_SIZE_32
	environment.background_mode = Environment.BG_SKY
	environment.sky = godot_sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.72, 0.6, 0.5)
	environment.fog_density = 0.0016
	environment.fog_sky_affect = 0.4
	# Haze pools in the low ground: basins and canyons fade before the ridges do.
	environment.fog_height = 8.0
	environment.fog_height_density = 0.02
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
	environment.adjustment_contrast = 1.08
	environment.adjustment_saturation = 1.12
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)


## Screen effects by the graphics preset (see Quality).
func set_effects(ssao: bool, glow: bool, ssil: bool, soft_shadows: bool) -> void:
	environment.ssao_enabled = ssao
	environment.glow_enabled = glow
	environment.ssil_enabled = ssil
	# A sun half a degree across: shadows sharp at the foot, softer further from what casts them.
	sun.light_angular_distance = 0.5 if soft_shadows else 0.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if soft_shadows else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS


## The planet's air as terraforming has made it (see Terraform.atmosphere): colours and haze ease toward
## it, so a stage change sweeps across the sky over a few seconds.
var _air := Terraform.atmosphere({})
var _overcast := 0.0


func set_atmosphere(air: Dictionary) -> void:
	_air = air


## Jump straight to the current air (loading, screenshots), without the slow sweep.
func snap_atmosphere() -> void:
	_sky_material.sky_top_color = _air.sky_top
	_sky_material.sky_horizon_color = _air.sky_horizon
	environment.fog_light_color = _air.sky_horizon
	environment.fog_density = _air.fog_density
	_overcast = float(_air.get("overcast", 0.0))


## 0 at night … 1 in full day.
func daylight() -> float:
	var angle := (day_fraction() - 0.25) * TAU
	return clampf(sin(angle) * 4.0 + 0.2, 0.0, 1.0)


## 0 at midnight … 0.5 at noon.
func day_fraction() -> float:
	return fmod(time, DAY_SECONDS) / DAY_SECONDS


func _process(delta: float) -> void:
	time += delta
	var angle := (day_fraction() - 0.25) * TAU
	# The sun rises in the east (+x), crosses high to the south, and sets in the west.
	var dir := Vector3(cos(angle), sin(angle), -0.35).normalized()
	sun.look_at_from_position(Vector3.ZERO, -dir, Vector3.UP)
	var daylight := clampf(dir.y * 4.0 + 0.2, 0.0, 1.0)
	# Under rain clouds the sun goes dim and shadows soften to almost nothing.
	_overcast = lerpf(_overcast, float(_air.get("overcast", 0.0)), minf(1.0, delta * 0.5))
	sun.light_energy = 1.6 * daylight * (1.0 - 0.7 * _overcast)
	sun.light_color = Color(1.0, 0.86, 0.7).lerp(Color(1.0, 0.97, 0.92), clampf(dir.y * 2.0, 0.0, 1.0))
	environment.ambient_light_energy = 0.25 + 0.6 * daylight
	_sky_material.sky_energy_multiplier = 0.15 + 0.85 * daylight
	var k := minf(1.0, delta * 0.5)
	_sky_material.sky_top_color = _sky_material.sky_top_color.lerp(_air.sky_top, k)
	_sky_material.sky_horizon_color = _sky_material.sky_horizon_color.lerp(_air.sky_horizon, k)
	_sky_material.ground_horizon_color = _sky_material.sky_horizon_color.darkened(0.3)
	environment.fog_light_color = environment.fog_light_color.lerp(_air.sky_horizon, k)
	environment.fog_density = lerpf(environment.fog_density, _air.fog_density, k)
