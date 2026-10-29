## The game scene: the moon's ground, sky and the player, put together in code.
extends Node3D

const WORLD_SEED := 20261029

var terrain_gen := TerrainGen.new(WORLD_SEED)
var terrain: TerrainField
var sky := SkyCycle.new()
var player := Player.new()


func _ready() -> void:
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://game/terrain/terrain.gdshader")
	ground.set_shader_parameter("grain", _noise_texture(1, 0.02, false))
	ground.set_shader_parameter("grit", _noise_texture(2, 0.09, true))
	terrain = TerrainField.new(terrain_gen, ground)
	add_child(terrain)
	add_child(sky)
	add_child(player)
	# The player waits, still, until the ground under the landing site has collision.
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = Vector3(0, terrain_gen.height(0, 0) + 0.1, 0)
	Capture.shot_requested.connect(_pose_for_shot)


func _process(delta: float) -> void:
	terrain.update_focus(delta, player.global_position)
	if player.process_mode == Node.PROCESS_MODE_DISABLED and terrain.has_collision_at(player.global_position.x, player.global_position.z):
		player.process_mode = Node.PROCESS_MODE_INHERIT


## Our own ground textures, generated from noise at load: seamless, mipmapped.
func _noise_texture(seed_offset: int, frequency: float, colored: bool) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = WORLD_SEED + seed_offset
	noise.frequency = frequency
	noise.fractal_octaves = 5
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.generate_mipmaps = true
	tex.noise = noise
	if colored:
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.55, 0.5, 0.48))
		ramp.set_color(1, Color(0.95, 0.9, 0.85))
		tex.color_ramp = ramp
	return tex


## Poses for the capture tool's named shots.
func _pose_for_shot(shot: String) -> void:
	match shot:
		"landing":
			sky.time = SkyCycle.DAY_SECONDS * 0.35
			player.view_yaw = 0.6
			player.view_pitch = -0.25
		"vista":
			sky.time = SkyCycle.DAY_SECONDS * 0.42
			player.view_yaw = 2.4
			player.view_pitch = -0.05
		"dusk":
			sky.time = SkyCycle.DAY_SECONDS * 0.72
			player.view_yaw = -1.2
			player.view_pitch = -0.15
