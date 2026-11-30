## Drills dig the ground away in the real game (v11 N2): a flown ship with a drill pointing down over bare
## ground grinds stone into its hold and sinks a hole there that the terrain's mesh and collision follow;
## a hand drill swung at bare ground digs a little too, and the holes are saved with the world.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var spot := Vector3(-34, 0, 22)
	spot.y = gen.height(spot.x, spot.z)
	var sb := ShipBody.new()
	sb.position = spot + Vector3(0, 2.2, 0)
	sb.ship.add(Vector3i.ZERO, "ship_drill", 3)
	sb.ship.add(Vector3i(0, 1, 0), "cockpit", 4)
	sb.ship.add(Vector3i(1, 1, 0), "cargo", 4)
	# The drill draws power: a reactor runs it.
	sb.ship.add(Vector3i(0, 2, 0), "reactor", 4)
	main.call("_add_ship", sb)
	player.global_position = sb.global_position + Vector3(3.5, 0, 0)
	await tree.physics_frame
	main.call("do_op", {"op": "board", "sid": sb.sid})
	if player.piloting != sb:
		return "couldn't board the drill ship"
	for i in 1200:
		await tree.physics_frame
		if Inventory.count(sb.hold, "stone") >= 6:
			break
	if Inventory.count(sb.hold, "stone") < 6:
		return "the drill ground %d stone from bare ground (ship at %s)" % [Inventory.count(sb.hold, "stone"), sb.global_position]
	var at := Vector3(sb.global_position.x, 0, sb.global_position.z)
	var sunk := spot.y - gen.height(at.x, at.z)
	if sunk < 0.8:
		return "6 stone ground out and the ground under the drill sank %.2f m" % sunk
	# The ground you see and stand on follows: a ray down meets the hole's floor, not the old ground.
	var floor_y := INF
	for f in 120:
		await tree.physics_frame
		var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, spot.y + 30.0, at.z), Vector3(at.x, spot.y - 30.0, at.z))
		q.exclude = [sb.get_rid(), player.get_rid()]
		var hit: Dictionary = (main as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and (main.get("terrain") as Node).is_ancestor_of(hit.collider):
			floor_y = (hit.position as Vector3).y
			if floor_y < spot.y - 0.5:
				break
	if floor_y > spot.y - 0.5:
		return "the terrain's collision didn't sink with the hole (ground %.2f, hit %.2f, height %.2f)" % [spot.y, floor_y, gen.height(at.x, at.z)]
	main.call("do_op", {"op": "unboard", "sid": sb.sid})
	# A hand drill swung down at bare ground digs a little of it away.
	var foot := Vector3(-60, 0, -40)
	player.global_position = Vector3(foot.x, gen.height(foot.x, foot.z) + 0.3, foot.z)
	player.inventory = {"hand_drill": 1}
	for f in 30:
		await tree.physics_frame
	var aim := Vector3(foot.x + 1.5, 0, foot.z)
	aim.y = gen.height(aim.x, aim.z)
	var eye := player.global_position + Vector3(0, 1.5, 0)
	var was := aim.y
	for blow in 3:
		main.call("_on_swung", eye, (aim - eye).normalized(), false)
	if was - gen.height(aim.x, aim.z) < 0.1:
		return "three hand-drill blows on bare ground dug %.2f m" % (was - gen.height(aim.x, aim.z))
	# The holes are saved with the world.
	main.call("_gather_save")
	var back := SaveData.parse((main.get("save") as SaveData).to_json())
	if back.error != "":
		return "a dug world doesn't save: %s" % back.error
	var again := TerrainGen.new(gen.world_seed, gen.body)
	again.load_dug((back.data as SaveData).dug)
	if absf(again.height(at.x, at.z) - gen.height(at.x, at.z)) > 0.02 or absf(again.height(aim.x, aim.z) - gen.height(aim.x, aim.z)) > 0.02:
		return "the holes weren't saved"
	return ""
