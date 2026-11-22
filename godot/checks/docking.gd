## Connectors in the real game: two ships with connectors side by side dock (R), the pilot's tanks fill
## from the other's, the pair moves as one, and R again undocks.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var at := player.global_position + Vector3(-20, 0, 20)
	var ground := gen.height(at.x, at.z)
	var a := ShipBody.new()
	a.position = Vector3(at.x, ground + 3.0, at.z)
	a.ship.add(Vector3i(0, 0, 0), "cockpit")
	a.ship.add(Vector3i(-1, 0, 0), "hydrogen_tank")
	a.ship.add(Vector3i(1, 0, 0), "connector")
	var b := ShipBody.new()
	b.position = a.position + Vector3(Ship.BLOCK * 3.0, 0, 0)
	b.ship.add(Vector3i(-1, 0, 0), "connector")
	b.ship.add(Vector3i(0, 0, 0), "hydrogen_tank")
	b.h2 = 1000.0
	main.call("_add_ship", a)
	main.call("_add_ship", b)
	await tree.create_timer(2.0).timeout
	player.board(a)
	a.piloted = true
	main.call("do_op", {"op": "dock", "sid": a.sid})
	if (main.get("_docks") as Array).size() != 1:
		return "connectors side by side didn't dock (gap %s)" % [a.connector_points()[0].distance_to(b.connector_points()[0])]
	if a.h2 < 999.0 or b.h2 > 1.0:
		return "docking didn't move the hydrogen across: pilot %s, other %s" % [a.h2, b.h2]
	var gap := a.global_position.distance_to(b.global_position)
	a.apply_central_impulse(Vector3(0, 6000, 0))
	await tree.create_timer(1.0).timeout
	if absf(a.global_position.distance_to(b.global_position) - gap) > 0.3:
		return "the docked pair came apart: gap %s, was %s" % [a.global_position.distance_to(b.global_position), gap]
	main.call("do_op", {"op": "dock", "sid": a.sid})
	if not (main.get("_docks") as Array).is_empty():
		return "R again didn't undock"
	return ""
