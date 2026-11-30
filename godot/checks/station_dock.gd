## Station docking and large-only blocks in the real game: a docking port won't go on a small ship; a
## small ship whose connector meets a station's docking port docks (R), unloads its hold into the
## station's cargo (keeping its turret bolts), fills its hydrogen and air from the station's tanks and is
## held there; the station's large refinery then smelts four batches at a time.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var at := player.global_position + Vector3(-6, 0, 14)
	var big := Ship.BLOCK * Ship.LARGE
	var station := ShipBody.new()
	station.ship.large = true
	station.position = Vector3(at.x, gen.height(at.x, at.z) + big * 0.5 + 0.3, at.z)
	station.ship.add(Vector3i(0, 0, 0), "docking_port")
	station.ship.add(Vector3i(1, 0, 0), "large_cargo")
	station.ship.add(Vector3i(1, 0, 1), "hydrogen_tank")
	station.ship.add(Vector3i(1, 0, -1), "oxygen_tank")
	station.ship.add(Vector3i(2, 0, 0), "large_refinery")
	# The refinery draws power: a reactor runs it.
	station.ship.add(Vector3i(2, 1, 0), "reactor", 4)
	var small := ShipBody.new()
	small.position = station.position - Vector3(big * 0.5 + Ship.BLOCK * 1.5 + 0.1, 0, 0)
	small.ship.add(Vector3i(0, 0, 0), "cockpit")
	small.ship.add(Vector3i(1, 0, 0), "connector")
	small.ship.add(Vector3i(-1, 0, 0), "cargo")
	small.ship.add(Vector3i(0, 0, 1), "hydrogen_tank")
	small.ship.add(Vector3i(0, 0, -1), "oxygen_tank")
	small.hold = {"iron_ore": 40, "iron_bolt": 3}
	main.call("_add_ship", station)
	main.call("_add_ship", small)
	if not str(main.call("validate_op", {"op": "ship_place", "sid": small.sid, "cell": [0, 1, 0], "kind": "docking_port", "dir": 4}, player.multiplayer.get_unique_id())).contains("grid"):
		return "a docking port was allowed on a small ship"
	var why: String = main.call("validate_op", {"op": "ship_place", "sid": station.sid, "cell": [0, 1, 0], "kind": "large_cargo", "dir": 4}, player.multiplayer.get_unique_id())
	if why != "":
		return "a large cargo container was refused on a station: %s" % why
	await tree.create_timer(2.0).timeout
	player.board(small)
	small.piloted = true
	station.h2 = 1000.0
	station.tank = 300.0
	small.h2 = 0.0
	small.tank = 0.0
	main.call("do_op", {"op": "dock", "sid": small.sid})
	if (main.get("_docks") as Array).size() != 1:
		return "a connector by a station's docking port didn't dock (gap %s)" % [small.connector_points()[0].distance_to(station.connector_points()[0])]
	if small.hold != {"iron_bolt": 3} or Inventory.count(station.hold, "iron_ore") != 40:
		return "docking at the station didn't unload the hold: ship %s, station %s" % [small.hold, station.hold]
	if small.h2 < 999.0 or small.tank < 250.0:
		return "the station didn't fill the ship's tanks: hydrogen %s, air %s" % [small.h2, small.tank]
	var gap := small.global_position.distance_to(station.global_position)
	small.apply_central_impulse(Vector3(0, 6000, 0))
	await tree.create_timer(1.0).timeout
	if absf(small.global_position.distance_to(station.global_position) - gap) > 0.3:
		return "the ship wasn't held at the port: gap %s, was %s" % [small.global_position.distance_to(station.global_position), gap]
	await tree.create_timer(Ship.REFINE_SECONDS + 0.5).timeout
	if Inventory.count(station.hold, "iron_ingot") < 4:
		return "the large refinery smelted %d bars in a cycle, not 4" % Inventory.count(station.hold, "iron_ingot")
	main.call("do_op", {"op": "dock", "sid": small.sid})
	if not (main.get("_docks") as Array).is_empty():
		return "R again didn't undock from the station"
	return ""
