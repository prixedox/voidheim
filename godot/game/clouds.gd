## A sheet of cloud high over you that follows you, curving down toward the horizon like a dome. Its
## cover follows the planet's air: none on a dead moon, banks of cumulus once it's wet. Drifts with time.
class_name Clouds
extends MeshInstance3D

const ALTITUDE := 320.0
const SPAN := 9000.0

var _material := ShaderMaterial.new()


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(SPAN, SPAN)
	plane.subdivide_width = 48
	plane.subdivide_depth = 48
	plane.flip_faces = true
	mesh = plane
	_material.shader = preload("res://game/clouds.gdshader")
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func follow(focus: Vector3, cover: float, daylight: float, horizon: Color) -> void:
	position = Vector3(focus.x, focus.y + ALTITUDE, focus.z)
	_material.set_shader_parameter("cover", cover)
	_material.set_shader_parameter("daylight", daylight)
	_material.set_shader_parameter("tint", horizon)
	visible = cover > 0.01
