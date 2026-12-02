## The key image in the real game (v13 Y2): the title's world is the game's own, grey but for the small
## circle of colour round the relay the pilot stands by, its mint line on the ground, the mesas dark.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var title := TitleBackdrop.new()
	main.add_child(title)
	for i in 10:
		await tree.process_frame
	var fx := title.find_children("*", "BreathFx", true, false)
	if fx.is_empty():
		return "the title's world isn't drained to grey"
	var mat: ShaderMaterial = (fx[0] as BreathFx).material_override
	var raw: Variant = mat.get_shader_parameter("spots")
	if raw == null:
		return "the title has no circle of colour round the relay"
	var spots: Array = raw
	if int(mat.get_shader_parameter("spot_count")) != 1 or (spots[0] as Vector4).z != Breath.KEY_ART_AIR:
		return "the title has no circle of colour round the relay: %s" % [spots.slice(0, 2)]
	var pilot := title.find_children("*", "PilotRig", true, false)
	if pilot.is_empty() or Vector2((spots[0] as Vector4).x, (spots[0] as Vector4).y).distance_to(Vector2((pilot[0] as Node3D).global_position.x, (pilot[0] as Node3D).global_position.z)) > Breath.KEY_ART_AIR:
		return "the pilot stands outside the relay's colour"
	var dark := title.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.material_overlay == SilhouetteFx.material())
	if dark.is_empty():
		return "the title's landmarks aren't dark shapes"
	title.queue_free()
	return ""
