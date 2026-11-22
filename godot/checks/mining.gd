## A pilot walks up to the nearest boulder, aims and swings until it breaks; the stone must land in the
## inventory and the node must count as mined.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var nodes: NodeField = main.get("nodes")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED and nodes.get_child_count() > 0:
			break
	var target: StaticBody3D = null
	for body: Node in nodes.get_children():
		if body.get_meta("kind") == "rock" and (target == null or (body as Node3D).global_position.length() < target.global_position.length()):
			target = body
	if target == null:
		return "no boulder spawned near the landing site"
	var id: String = target.get_meta("node_id")
	# Stand 2 m from it on its far side from the centre, and look at it.
	var to := target.global_position
	var away := Vector3(to.x, 0, to.z).normalized()
	player.global_position = to + away * 2.0 + Vector3(0, 0.5, 0)
	var look := to - player.global_position
	player.view_yaw = atan2(-look.x, -look.z)
	player.view_pitch = -0.35
	for f in 30:
		await tree.physics_frame
	for swing in 20:
		player.vitals.stamina = 100.0
		player.call("_try_swing")
		await tree.create_timer(0.8).timeout
		if nodes.mined.has(id):
			break
	if not nodes.mined.has(id):
		return "boulder %s never broke; stone held %d" % [id, Inventory.count(player.inventory, "stone")]
	if Inventory.count(player.inventory, "stone") < 3:
		return "broke the boulder but got %s" % [player.inventory]
	return ""
