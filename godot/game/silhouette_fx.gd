## Silhouettes in the grey (v13 Z1, sim/silhouettes.gd): the one overlay material that darkens far shapes,
## put on every mesh under a node.
class_name SilhouetteFx
extends RefCounted

static var _material: ShaderMaterial


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://game/silhouette.gdshader")
		_material.set_shader_parameter("near_d", Silhouettes.NEAR)
		_material.set_shader_parameter("far_d", Silhouettes.FAR)
		_material.set_shader_parameter("shade", Silhouettes.SHADE)
		# After the colour-is-air pass (BreathFx, first of the see-through pass), which reads the screen before transparent things and
		# would paint over the shading.
		_material.render_priority = 20
	return _material


## Every mesh under `node` darkens with distance (not particles: smoke and steam stay as they are).
static func apply(node: Node) -> void:
	for mi: Node in node.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = material()
