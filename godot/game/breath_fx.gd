## Colour is air (sim/breath.gd, breath.gdshader): a screen-wide quad parented to the camera that drains the
## view to grey away from air. main.gd tells it where the air is, the pilot's place and air, and how far
## terraforming has brought the world's colour back.
class_name BreathFx
extends MeshInstance3D

var _material := ShaderMaterial.new()


func _init() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	mesh = quad
	_material.shader = preload("res://game/breath.gdshader")
	_material.set_shader_parameter("dead_colour", Breath.DEAD_COLOUR)
	# After the heat haze and every other screen-reading pass.
	_material.render_priority = 10
	material_override = _material
	extra_cull_margin = 16384.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Where the air is (`spots` as x, z and the colour's reach, see Breath.bloom_radius), the pilot at `suit`
## with `air_share` of a full suit, and the world's colour from terraforming (Breath.world_colour).
func show_air(spots: Array[Vector3], suit: Vector3, air_share: float, world: float) -> void:
	var packed := Breath.pack_sized(spots, Vector2(suit.x, suit.z))
	_material.set_shader_parameter("spots", packed)
	_material.set_shader_parameter("spot_count", mini(spots.size(), Breath.MAX_SPOTS))
	_material.set_shader_parameter("suit", suit)
	_material.set_shader_parameter("suit_radius", Breath.suit_radius(air_share))
	_material.set_shader_parameter("world", world)


## How at home the pilot is (0 … 1, Breath.home_step): the view warms.
func show_home(home: float) -> void:
	_material.set_shader_parameter("home", home)
