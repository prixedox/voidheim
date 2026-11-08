## Materials from the shared surface shader (rock, chitin, fabric, hide, plate), cached by their settings.
class_name Surface
extends RefCounted

enum Pattern { ROCK, CHITIN, FABRIC, HIDE, PLATE }

static var _cache := {}


## A shared material. Don't change it afterwards: everything with these settings uses it.
static func material(pattern: Pattern, color: Color, rough: float, metal: float = 0.0, scale: float = 1.0) -> ShaderMaterial:
	var key := [pattern, color, rough, metal, scale]
	if not _cache.has(key):
		_cache[key] = make(pattern, color, rough, metal, scale)
	return _cache[key]


## A material of its own, for one that changes (a creature's glow as it winds up a strike).
static func make(pattern: Pattern, color: Color, rough: float, metal: float = 0.0, scale: float = 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	# Creatures catch a little light on their edges, which helps them read against the ground.
	m.set_shader_parameter("rim", 0.25 if pattern in [Pattern.CHITIN, Pattern.HIDE, Pattern.PLATE] else 0.0)
	m.shader = preload("res://game/surface.gdshader")
	m.set_shader_parameter("pattern", int(pattern))
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("scale", scale)
	return m
