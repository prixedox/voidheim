## Landing gear in the real game: a ship set down on its gear locks in place once left, and unlocks
## when flown; a ship without gear doesn't lock.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var made: Array[ShipBody] = []
	for n in 2:
		var at := player.global_position + Vector3(-20 + n * 12, 0, 20)
		var sb := ShipBody.new()
		sb.position = Vector3(at.x, gen.height(at.x, at.z) + 4.0, at.z)
		sb.ship.add(Vector3i(0, 0, 0), "cockpit")
		sb.ship.add(Vector3i(1, 0, 0), "armor")
		if n == 0:
			sb.ship.add(Vector3i(0, -1, 0), "landing_gear")
			sb.ship.add(Vector3i(1, -1, 0), "landing_gear")
		main.call("_add_ship", sb)
		made.append(sb)
	await tree.create_timer(5.0).timeout
	if not made[0].freeze:
		return "a ship standing on its landing gear didn't lock (speed %s)" % made[0].linear_velocity
	if made[1].freeze:
		return "a ship without landing gear locked"
	made[0].piloted = true
	await tree.create_timer(0.3).timeout
	if made[0].freeze:
		return "a parked ship stayed locked once flown"
	return ""
