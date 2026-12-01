## Cinder's heat haze over the view (heat_haze.gdshader): a screen-wide quad parented to the camera, shown
## only on a lava world above Low quality.
class_name HeatHaze
extends MeshInstance3D


func _init() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	mesh = quad
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/heat_haze.gdshader")
	material_override = m
	extra_cull_margin = 16384.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## On for a lava world when the quality allows it.
func configure(ground: String, allowed: bool) -> void:
	visible = ground == "lava" and allowed
