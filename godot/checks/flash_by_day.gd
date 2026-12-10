## A blow's flash reads by day (v14 U2): laid over the view, not added to it (added to sunlit sand it hardly
## showed), and still at full strength a couple of frames after it blinks on.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	for i in 60:
		await tree.process_frame
	var before := main.get_child_count()
	Effects.flash(main, Vector3(0, 2, -4), Color(1.0, 0.6, 0.25))
	var glow := main.get_child(before) as MeshInstance3D
	if glow == null:
		return "no flash"
	await tree.process_frame
	await tree.process_frame
	var m := glow.material_override as StandardMaterial3D
	if m.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
		return "the flash is added to the view, which washes out by day"
	if m.albedo_color.a < 0.95:
		return "the flash is already fading two frames in (%.2f)" % m.albedo_color.a
	return ""
