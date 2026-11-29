## The large grid in the real game: a new ship started on the large grid has blocks twice as wide, a
## large station (no thrusters) built in mid-air stays anchored, its blocks cost four times as much, and
## a wheel can't go on it.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var at := player.global_position + Vector3(20, 0, 0)
	at.y = gen.height(at.x, at.z) + 12.0
	main.call("do_op", {"op": "ship_place", "sid": 0, "cell": [0, 0, 0], "kind": "armor", "dir": 4, "at": at, "yaw": 0.0, "large": true})
	var ships: Array = main.get("ships")
	var sb: ShipBody = ships.back()
	if not sb.ship.large:
		return "a ship started on the large grid isn't large"
	main.call("do_op", {"op": "ship_place", "sid": sb.sid, "cell": [1, 0, 0], "kind": "armor", "dir": 4})
	main.call("do_op", {"op": "ship_place", "sid": sb.sid, "cell": [0, 0, 1], "kind": "cargo", "dir": 4})
	if sb.ship.blocks.size() != 3:
		return "the station has %d blocks, not 3" % sb.ship.blocks.size()
	var shape := sb.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D
	if not is_equal_approx((shape.shape as BoxShape3D).size.x, Ship.BLOCK * Ship.LARGE):
		return "a large block's box is %s m wide" % (shape.shape as BoxShape3D).size.x
	if main.call("validate_op", {"op": "ship_place", "sid": sb.sid, "cell": [0, 1, 0], "kind": "wheel", "dir": 4}, player.multiplayer.get_unique_id()) == "":
		return "a wheel was allowed on the large grid"
	player.global_position = at + Vector3(0, -10, 8)
	await tree.create_timer(2.0).timeout
	if sb.global_position.distance_to(at) > 0.2:
		return "the station drifted %.2f m from where it was built" % sb.global_position.distance_to(at)
	if sb.ship.hold_capacity() != 8 * int(Ship.BLOCKS.cargo.cargo):
		return "a large cargo container holds %d" % sb.ship.hold_capacity()
	return ""
