## v14 M1: the host takes a weld from the guest flying the ship even when the guest's reported place lags
## far behind the host's copy of it (it was refused "out of reach" under load); someone else that far
## off is still refused.
extends RefCounted

const PEER := 9001


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var at := player.global_position + Vector3(-20, 0, 20)
	var sb := ShipBody.new()
	sb.position = Vector3(at.x, gen.height(at.x, at.z) + 3.0, at.z)
	sb.ship.add(Vector3i.ZERO, "cockpit")
	main.call("_add_ship", sb)
	await tree.process_frame
	# The guest says it is 60 m below its ship: its copy lags the host's.
	Net.others[PEER] = {"pos": sb.global_position - Vector3(0, 60, 0)}
	var weld := {"op": "ship_weld", "sid": sb.sid, "cell": [0, 0, 0], "plates": 1}
	var take := {"op": "hold_take", "sid": sb.sid}
	sb.pilot_peer = PEER
	var why := WorldOps.validate(main, weld, PEER)
	var why_take := WorldOps.validate(main, take, PEER)
	sb.pilot_peer = 0
	var stranger := WorldOps.validate(main, weld, PEER)
	Net.others.erase(PEER)
	if why != "":
		return "the host refused its pilot's weld: %s" % why
	if why_take != "":
		return "the host refused its pilot's take from the hold: %s" % why_take
	if not stranger.begins_with("out of reach"):
		return "a weld from 60 m off, not the pilot, wasn't refused (%s)" % stranger
	return ""
