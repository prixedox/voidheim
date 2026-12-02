## The pilot reads first in a frame (v13 Y4): the pilot in the real game wears a mint visor and orange
## stripes, in colours the breath pass's grey leaves be, and the suit worn doesn't tint them.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var rig: PilotRig = player.rig
	if rig.accents < PilotLook.PARTS.size():
		return "the pilot wears %d accent surfaces, wants %d" % [rig.accents, PilotLook.PARTS.size()]
	rig.wear("composite_suit")
	var seen := {}
	for mi: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i) as StandardMaterial3D
			var base := mi.mesh.surface_get_material(i)
			if mat == null or base == null or not PilotLook.PARTS.has(base.resource_name):
				continue
			seen[base.resource_name] = true
			if not mat.albedo_color.is_equal_approx(PilotLook.PARTS[base.resource_name]):
				return "the %s is %s under a suit" % [base.resource_name, mat.albedo_color]
			if PilotLook.accent(mat.albedo_color) < 0.99:
				return "the %s greys outside air" % base.resource_name
	if seen.size() < PilotLook.PARTS.size():
		return "the pilot shows only %s" % [seen.keys()]
	return ""
