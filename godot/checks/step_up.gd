## Ledges in the real game: walking into a 0.25 m lip carries the pilot up onto it without a jump, and a
## 0.6 m wall stops them.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var climbed := await _walk_at(main, player, gen, 0.25)
	if climbed < 0.2:
		return "walking into a 0.25 m ledge lifted the pilot only %.2f m" % climbed
	climbed = await _walk_at(main, player, gen, 0.6)
	if climbed > 0.1:
		return "walking into a 0.6 m wall lifted the pilot %.2f m" % climbed
	return ""


## Lays a flat slab in the air with a ledge `rise` high ahead along the camera's look, walks into it for
## two seconds and returns how far the pilot ended above the slab.
func _walk_at(main: Node, player: VoidPlayer, gen: TerrainGen, rise: float) -> float:
	var tree := main.get_tree()
	var ahead := -player.camera.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var at := player.global_position + Vector3(40, 0, 40)
	var top := gen.height(at.x, at.z) + 20.0
	var slab := _box(main, Vector3(12, 1, 12), Vector3(at.x, top - 0.5, at.z))
	var ledge := _box(main, Vector3(12, 1, 12), Vector3(at.x, top - 0.5 + rise, at.z) + ahead * 8.0)
	ledge.look_at(ledge.global_position + ahead)
	player.global_position = Vector3(at.x, top + 0.1, at.z)
	player.velocity = Vector3.ZERO
	await tree.create_timer(0.5).timeout
	Input.action_press("move_forward")
	await tree.create_timer(2.0).timeout
	Input.action_release("move_forward")
	await tree.create_timer(0.3).timeout
	var climbed := player.global_position.y - top
	slab.queue_free()
	ledge.queue_free()
	return climbed


func _box(main: Node, size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	main.add_child(body)
	body.global_position = at
	return body
