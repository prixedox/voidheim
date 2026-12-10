## Boulder fields and cliff rock in the real game: squares build round you and drop behind as you go, a
## big stone stands solid, and steep ground gets its rock from the worker threads.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var rocks: RockField = main.get("rocks")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	# v14 P1: the field caught up round the landing site before it is counted, not a second after the
	# pilot wakes (since N2 that is nearly at once, with the rock still coming in).
	await _caught_up(tree, rocks)
	var near_start := rocks.built()
	if near_start < 20:
		return "only %d squares of rock built round the landing site" % near_start
	# A steep cell and a big stone near it, worked out from the seed as the field does.
	var none: Array[Vector3] = []
	var steep := Vector2i.MAX
	var big := {}
	for r in range(1, 8):
		for i in range(-r, r + 1):
			for j in range(-r, r + 1):
				var sq := Vector2i(i, j)
				if steep == Vector2i.MAX and not RockFields.cliff_cells(gen, sq).is_empty():
					steep = sq
				if big.is_empty():
					for b: Dictionary in RockFields.boulders(gen, sq, none):
						if float(b.size) >= 2.2:
							big = b
							big.sq = sq
							break
	if steep == Vector2i.MAX or big.is_empty():
		return "no steep ground or big stone within 900 m to look at"
	for target: Vector2i in [steep, big.sq as Vector2i]:
		var c := (Vector2(target) + Vector2(0.5, 0.5)) * RockFields.SQUARE
		player.global_position = Vector3(c.x, gen.height(c.x, c.y) + 0.5, c.y)
		await tree.create_timer(2.0).timeout
	var stones: Array = rocks.square_contents(big.sq as Vector2i)[0]
	if stones.is_empty():
		return "the big stone's square %s stands empty" % [big.sq]
	var top := Vector3(big.x, gen.height(big.x, big.z) + float(big.size) * 3.0, big.z)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, top - Vector3(0, float(big.size) * 4.0, 0)))
	if hit.is_empty() or not (hit.collider is StaticBody3D) or (hit.position as Vector3).y < gen.height(big.x, big.z) + float(big.size) * 0.3:
		return "a %.1f m stone isn't solid: a ray down hits %s" % [big.size, hit]
	var steep_mesh: Variant = null
	for i in 600:
		steep_mesh = rocks.square_contents(steep)[1]
		if steep_mesh != null:
			break
		await tree.process_frame
	if steep_mesh == null:
		return "steep square %s got no cliff rock" % [steep]
	# Far away, the old squares go and new ones come.
	player.global_position = Vector3(900, gen.height(900.0, 0.0) + 0.5, 0)
	await tree.create_timer(3.0).timeout
	await _caught_up(tree, rocks)
	if rocks.has_square(Vector2i(0, 0)) or rocks.built() > near_start * 2:
		return "the squares round the landing site stayed built 900 m away (%d built)" % rocks.built()
	if rocks.built() < 20:
		return "only %d squares built round a new spot" % rocks.built()
	return ""


## Until the field has built every square it wants round the focus (and some frames on, as it looks again
## only after a move or a build).
func _caught_up(tree: SceneTree, rocks: RockField) -> void:
	var still := 0
	for i in 1200:
		await tree.process_frame
		still = still + 1 if not bool(rocks.get("_behind")) else 0
		if still >= 30:
			return
