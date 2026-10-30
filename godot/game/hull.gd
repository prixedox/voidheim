## Materials for built things, all from the one plated hull shader.
class_name Hull
extends RefCounted

static var _cache := {}


static func material(color: Color, panel: float = 1.0, metal: float = 0.3, rough: float = 0.5, grime: float = 0.35) -> ShaderMaterial:
	var key := [color, panel, metal, rough, grime]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/hull.gdshader")
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("panel", panel)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("grime", grime)
	_cache[key] = m
	return m
