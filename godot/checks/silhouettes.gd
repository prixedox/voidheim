## Silhouettes in the grey in the real game (v13 Z1): the far shapes carry the darkening overlay, and one
## looked at from afar is sighted and goes on the map as a question mark until you go there.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var save: SaveData = main.get("save")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var shapes: Array[Dictionary] = main.get("_shapes")
	if shapes.is_empty():
		return "no shapes to stand out in the grey"
	var wreck: Node3D = (main.get("wrecks") as Dictionary).values()[0].node
	var dark := wreck.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.material_overlay == SilhouetteFx.material())
	if dark.is_empty():
		return "a wreck has no silhouette overlay"
	# Stand 300 m off the first unmarked shape and look at it.
	var sh: Dictionary = shapes.filter(func(s: Dictionary) -> bool: return not s.get("marked", false))[0]
	var at: Vector2 = sh.at
	var from := at + Vector2(300, 0)
	var terrain_gen: TerrainGen = main.get("terrain_gen")
	player.global_position = Vector3(from.x, terrain_gen.height(from.x, from.y) + 1.0, from.y)
	player.velocity = Vector3.ZERO
	player.view_yaw = atan2(at.x - from.x, at.y - from.y) + PI
	player.view_pitch = 0.0
	if save.sighted.has(sh.id):
		return "%s was sighted before it was seen" % sh.id
	# Held still until the ground out there has collision (Main), and the camera with it: under load that
	# took longer than the look below, so wait for it first (v14 W3, failed twice in full runs).
	await tree.process_frame
	for i in 1200:
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
		await tree.create_timer(0.05).timeout
	await tree.create_timer(2.5).timeout
	if not save.sighted.has(sh.id):
		return "looking at %s from 300 m didn't sight it (look %s)" % [sh.id, -player.camera.global_basis.z]
	var markers: Array[Dictionary] = main.call("_map_markers")
	if not markers.any(func(m: Dictionary) -> bool: return m.at == at and m.label == "?"):
		return "the sighted %s isn't a question on the map" % sh.id
	return ""
