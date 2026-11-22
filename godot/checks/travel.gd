## Travel in the real game: a hydrogen ship climbs past escape height, the trip to Cinder burns its fuel
## and reloads the world as Cinder with you aboard above new land; going home finds the floor you left.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var base: Base = main.get("base")
	base.place("cell:3:3", "floor", gen.height(7, 7) + 0.1)
	var sb := ShipBody.new()
	sb.position = Vector3(10, gen.height(10, 10) + SolarSystem.ESCAPE_ALTITUDE + 50.0, 10)
	sb.ship.add(Vector3i.ZERO, "cockpit")
	sb.ship.add(Vector3i(0, -1, 0), "hydrogen_thruster", 3)
	sb.ship.add(Vector3i(1, 0, 0), "hydrogen_tank")
	sb.h2 = 4000.0
	main.call("_add_ship", sb)
	player.board(sb)
	await tree.physics_frame
	var outhold_height := gen.height(200, 200)
	var cost := SolarSystem.trip_fuel("outhold", "cinder")
	main.call("travel", "cinder")
	for i in 30:
		await tree.process_frame
	var there := tree.current_scene
	if there == main or there.get("save").body != "cinder":
		return "the world did not become Cinder"
	var p2: VoidPlayer = there.get("player")
	for i in 900:
		await tree.process_frame
		if p2.piloting != null:
			break
	if p2.piloting == null:
		return "not aboard the ship on arrival"
	if absf(p2.piloting.h2 - (4000.0 - cost)) > 1.0:
		return "fuel after the trip %s, expected %s" % [p2.piloting.h2, 4000.0 - cost]
	if (there.get("terrain_gen") as TerrainGen).height(200, 200) == outhold_height:
		return "Cinder has Outhold's land"
	if not (there.get("base") as Base).pieces.is_empty():
		return "Outhold's floor followed you to Cinder"
	# Climb and go home.
	p2.piloting.global_position.y += SolarSystem.ESCAPE_ALTITUDE + 100.0
	p2.piloting.h2 = 4000.0
	there.call("travel", "outhold")
	for i in 30:
		await tree.process_frame
	var home := tree.current_scene
	if home.get("save").body != "outhold" or not (home.get("base") as Base).pieces.has("cell:3:3"):
		return "back on Outhold the floor is gone: %s" % [(home.get("base") as Base).pieces]
	return ""
