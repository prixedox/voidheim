## See-through things show (v14 V5). The colour-is-air pass (BreathFx) paints the whole frame from the screen
## copied before the see-through pass; drawn last it painted over smoke, glows, build ghosts, the heat haze and
## the air shimmer. It must draw before every other see-through material, and a jet flame not yet lit must not
## draw its stray puffs (shown once nothing hid them).
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var m := main as Main
	for i in 60:
		await tree.process_frame
	m.build_mode = true
	m.player.building = true
	for i in 10:
		await tree.process_frame
	var first: int = (m.breath_fx.material_override as Material).render_priority
	var seen := 0
	for n: Node in m.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if g == m.breath_fx:
			continue
		for mat: Material in _materials(g):
			if _see_through(mat):
				seen += 1
				if mat.render_priority <= first:
					return "%s (%s) draws before the colour pass, which paints over it" % [g.get_path(), mat]
	if seen == 0:
		return "no see-through materials found to test"
	var flame := Effects.flame()
	main.add_child(flame)
	if flame.is_visible_in_tree():
		flame.queue_free()
		return "a jet flame never lit is drawn"
	Effects.burn(flame, true)
	var lit := flame.is_visible_in_tree()
	flame.queue_free()
	if not lit:
		return "a lit jet flame isn't drawn"
	return ""


func _materials(g: GeometryInstance3D) -> Array[Material]:
	var out: Array[Material] = []
	for mat: Material in [g.material_override, g.material_overlay]:
		if mat:
			out.append(mat)
	if g is MeshInstance3D and (g as MeshInstance3D).mesh:
		for i in (g as MeshInstance3D).mesh.get_surface_count():
			var mat := (g as MeshInstance3D).get_active_material(i)
			if mat:
				out.append(mat)
	return out


func _see_through(mat: Material) -> bool:
	if mat is BaseMaterial3D:
		return (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
		var code := (mat as ShaderMaterial).shader.code
		return code.contains("blend_") or code.contains("hint_screen_texture")
	return false
