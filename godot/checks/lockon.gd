## Lock-on in the real game: lock onto the stalker in front, circle it, and it stays in view and in the
## brackets; it lets go when the stalker dies.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var hud: Hud = main.get("hud")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var centre := Vector3(60, gen.height(60.0, 0.0), 0)
	player.global_position = centre + Vector3(0, 0.3, 8)
	player.view_yaw = 0.0
	await tree.create_timer(0.5).timeout
	var stalker: Creature = main.call("spawn_creature", "stalker", centre + Vector3(0, 0.5, 0))
	stalker.process_mode = Node.PROCESS_MODE_DISABLED
	main.call("toggle_lock")
	if player.lock_target != stalker:
		return "didn't lock onto the stalker ahead: %s" % player.lock_target
	# Walk a half circle round it; the view must follow while the mouse does nothing.
	for step in 30:
		var a := PI * step / 30.0
		player.global_position = centre + Vector3(sin(a) * 8.0, gen.height(60.0 + sin(a) * 8.0, cos(a) * 8.0) - centre.y + 0.3, cos(a) * 8.0)
		await tree.create_timer(0.05).timeout
	await tree.create_timer(0.4).timeout
	await tree.process_frame
	await tree.process_frame
	if not player.camera.is_position_in_frustum(stalker.global_position):
		return "circled the stalker and lost it from view (yaw %.2f)" % player.view_yaw
	var to := stalker.global_position - player.camera.global_position
	var ahead := -player.camera.global_basis.z
	if Vector2(ahead.x, ahead.z).normalized().dot(Vector2(to.x, to.z).normalized()) < 0.9:
		return "the camera doesn't face the locked stalker"
	if not hud.lock_shown():
		return "no lock brackets on the stalker"
	stalker.take_hit(10000.0, player.global_position, 1.0)
	await tree.process_frame
	await tree.process_frame
	if player.lock_target != null or hud.lock_shown():
		return "the lock held on a dead stalker"
	main.call("toggle_lock")
	if player.lock_target != null:
		return "locked onto nothing"
	return ""
