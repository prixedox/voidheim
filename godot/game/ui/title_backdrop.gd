## Behind the title: the game's own world at dusk. The pilot stands on the plain against the low sun, the
## crashed pod beside, dust blowing past beyond them, and the camera swaying slowly to and fro.
## v13 Y2, the key image: the world grey, the pilot in the small circle of colour round an oxygen relay, its
## mint line on the ground, and the mesas dark shapes in the haze (the same as the game's: BreathFx,
## SilhouetteFx). Captured as godot/art/key_art.png (--capture=key_art) for the splash and the store page.
class_name TitleBackdrop
extends Node3D

## A seed whose landing site has mesas on the skyline from the pod.
const SEED := 4242
const BODY := "outhold"
## Seconds for the camera's slow sway to and fro, and how far it swings either way (radians).
const SWAY_SECONDS := 90.0
const SWAY := 0.35
## Where the camera looks from round the pilot: into the low sun, the pod off to the right.
const VIEW_ANGLE := 0.3

var _gen := TerrainGen.new(SolarSystem.body_seed(SEED, BODY), BODY)
var _sky := SkyCycle.new()
var _terrain: TerrainField
var _camera := Camera3D.new()
var _pilot := PilotRig.new()
var _around := Vector3.ZERO
var _t := 0.0
var _dust_wait := 0.0
var _breath := BreathFx.new()
var _relay := Vector3.ZERO


func _ready() -> void:
	add_child(_sky)
	_sky.set_body(BODY)
	_sky.time = SkyCycle.DAY_SECONDS * 0.725
	var name: String = SettingsPanel.load_settings().quality
	var level := Scenery.quality(name)
	GraphicsQuality.apply(level, get_viewport(), _sky.environment, _sky.sun)
	# The backdrop goes without bounced light and volumetric fog, to keep the menu light.
	_sky.environment.ssil_enabled = false
	_sky.environment.ssao_enabled = false
	_sky.set_look(GraphicsQuality.level(level).glow, false, GraphicsQuality.level(level).soft_shadows)
	var q := Scenery.of(name)
	var ground := TerrainField.ground_material(SEED, BODY)
	ground.set_shader_parameter("detail", 1.0 if q.ground_detail else 0.0)
	_terrain = TerrainField.new(_gen, ground)
	add_child(_terrain)
	var marks := LandmarkField.new(_gen, Landmarks.of(_gen, [Vector2(6, -4)]), SolarSystem.BODIES[BODY].palette)
	add_child(marks)
	SilhouetteFx.apply(marks)
	var pod := Pod.new()
	add_child(pod)
	pod.position = Vector3(6, _gen.height(6, -4), -4)
	_around = Vector3(12.0, _gen.height(12.0, 2.0), 2.0)
	add_child(_pilot)
	_pilot.position = _around
	# Turned away from the pod, toward the open plain.
	_pilot.rotation.y = 2.3
	_camera.fov = 52.0
	_camera.current = true
	add_child(_camera)
	_add_relay()
	_camera.add_child(_breath)
	_place_camera()


func _process(delta: float) -> void:
	_t += delta
	_terrain.update_focus(delta, _around)
	_place_camera()
	var spots: Array[Vector3] = [Vector3(_relay.x, _relay.z, Breath.KEY_ART_AIR)]
	_breath.show_air(spots, _around, 1.0, 0.0)
	_dust_wait -= delta
	if _dust_wait <= 0.0:
		_dust_wait = randf_range(0.25, 0.6)
		# Beyond the pilot, never in the lens.
		var ahead := (_around - _camera.global_position) * Vector3(1, 0, 1)
		var gust := _around + ahead.normalized() * randf_range(4.0, 22.0) + ahead.normalized().cross(Vector3.UP) * randf_range(-12.0, 12.0)
		Effects.dust(self, Vector3(gust.x, _gen.height(gust.x, gust.z) + 0.2, gust.z), Color(0.62, 0.52, 0.42), randf_range(1.4, 2.6))


## Low and off to one side, the pilot on the right third so the menu has the left.
func _place_camera() -> void:
	var a := VIEW_ANGLE + SWAY * sin(TAU * _t / SWAY_SECONDS)
	var eye := _around + Vector3(cos(a) * 6.5, 0, sin(a) * 6.5)
	eye.y = maxf(_gen.height(eye.x, eye.z) + 1.2, _around.y + 1.6)
	_camera.global_position = eye
	var side := Vector3(-sin(a), 0, cos(a))
	_camera.look_at(_around + Vector3(0, 1.3, 0) + side * 2.2, Vector3.UP)


## An oxygen relay a couple of metres off the pilot, its colour round them both (as Base builds one: the
## oxygen mast, slimmer and taller, and its blue beacon).
func _add_relay() -> void:
	var scene := (preload("res://art/habitat.glb") as PackedScene).instantiate()
	var mast := scene.find_child("o2_generator", true, false) as MeshInstance3D
	var mesh: Mesh = mast.mesh if mast != null else null
	scene.free()
	_relay = _around + Vector3(-2.6, 0, 2.6)
	_relay.y = _gen.height(_relay.x, _relay.z)
	if mesh != null:
		var relay := MeshInstance3D.new()
		relay.mesh = mesh
		relay.scale = Vector3(0.45, 1.05, 0.45)
		relay.position = _relay
		add_child(relay)
	var beacon := OmniLight3D.new()
	beacon.light_color = Color(0.4, 0.75, 1.0)
	beacon.light_energy = 0.7
	beacon.omni_range = 5.0
	beacon.position = _relay + Vector3(0, 1.6, 0)
	add_child(beacon)
