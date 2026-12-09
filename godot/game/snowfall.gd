## v14 X4: snow on what you build. On a frost world (`on`, set by Main from its storm kind) every base piece
## and ship block wears the snow overlay (snow_cap.gdshader) on its up-facing faces, as thick as
## VoidWeather.settled_snow says, set each frame. The overlay slot is shared: a piece's build glow and a
## worn block's scorch take it for a while and hand it back through rest().
class_name Snowfall
extends RefCounted

static var on := false
static var _material: ShaderMaterial = null


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://game/snow_cap.gdshader")
	return _material


## The overlay a mesh rests with: the snow on a frost world, nothing elsewhere.
static func rest() -> Material:
	return material() if on else null


## Lay the snow on `node`'s meshes that have no other overlay (not the doorway shimmer or a flame).
static func dress(node: Node) -> void:
	if not on:
		return
	for m: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.material_overlay == null and mi.name != "Shimmer" and mi.get_parent().name != "Flame":
			mi.material_overlay = material()


## Take the snow off `node`'s meshes (a roof put up over it).
static func strip(node: Node) -> void:
	for m: Node in node.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).material_overlay == _material and _material != null:
			(m as MeshInstance3D).material_overlay = null


## How thick it lies now (VoidWeather.settled_snow).
static func cover(amount: float) -> void:
	if on:
		material().set_shader_parameter("share", VoidWeather.snow_share(amount))
