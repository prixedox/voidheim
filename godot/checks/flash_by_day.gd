## A blow's flash reads by day (v14 U2): laid over the view, not added to it (added to sunlit sand it hardly
## showed), and still at full strength a frame after it blinks on.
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
	var m := glow.material_override as StandardMaterial3D
	if m.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
		return "the flash is added to the view, which washes out by day"
	# Judged only on a frame shorter than the hold: a loaded machine's long frame passes it (v14 T3).
	var dt := main.get_process_delta_time()
	if dt < 0.035 and m.albedo_color.a < 0.95:
		return "the flash is already fading a frame (%.3f s) in (%.2f)" % [dt, m.albedo_color.a]
	return ""
