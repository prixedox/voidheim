## Ship drills and refineries in the real game: a ship with a drill pointing down, a cargo container and a
## refinery set over an ore node; boarded, its drill grinds the node out and the ore lands in the hold, the
## refinery turns ore there into bars, and a pilot back on foot takes the hold into the pack from the
## container. The hold survives a save.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var nodes: NodeField = main.get("nodes")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var target: StaticBody3D = null
	for cell: Vector2i in nodes.get("_cells"):
		for body: Node in nodes.get("_cells")[cell]:
			var b := body as StaticBody3D
			if b.get_meta("kind") in ["iron", "copper"] and (target == null or b.global_position.distance_to(player.global_position) < target.global_position.distance_to(player.global_position)):
				target = b
	if target == null:
		return "no iron or copper node near the start to drill"
	var id: String = target.get_meta("node_id")
	var sb := ShipBody.new()
	sb.position = target.global_position + Vector3(0, 2.2, 0)
	sb.ship.add(Vector3i.ZERO, "ship_drill", 3)
	sb.ship.add(Vector3i(0, 1, 0), "cockpit", 4)
	sb.ship.add(Vector3i(1, 1, 0), "cargo", 4)
	sb.ship.add(Vector3i(-1, 1, 0), "ship_refinery", 4)
	# Drills and refineries draw power: a reactor runs them.
	sb.ship.add(Vector3i(0, 2, 0), "reactor", 4)
	main.call("_add_ship", sb)
	player.global_position = sb.global_position + Vector3(3.5, 0, 0)
	await tree.physics_frame
	var pack := player.inventory.duplicate()
	main.call("do_op", {"op": "board", "sid": sb.sid})
	if player.piloting != sb:
		return "couldn't board the drill ship"
	if (sb.get("_bits") as Array).size() != 1:
		return "the drill has no bit to spin"
	var bit: Node3D = sb.get("_bits")[0]
	var turned := bit.basis
	for i in 900:
		await tree.physics_frame
		if nodes.mined.has(id):
			break
	if not nodes.mined.has(id):
		return "the drill never broke the node (hold %s, ship at %s, node at %s)" % [sb.hold, sb.global_position, target.global_position]
	if bit.basis.is_equal_approx(turned):
		return "the drill bit didn't spin while flown"
	if Ship.held(sb.hold) == 0:
		return "the node broke but nothing went into the hold"
	if player.inventory != pack:
		return "drilling changed the pack (hold %s)" % [sb.hold]
	main.call("do_op", {"op": "hold_stow", "sid": sb.sid, "items": {"iron_ore": 4}})
	var bars := 0
	# Batches come on game time, every Ship.REFINE_SECONDS; headless frames run faster than that.
	for i in 40:
		await tree.create_timer(0.5).timeout
		bars = Inventory.count(sb.hold, "iron_ingot") + Inventory.count(sb.hold, "copper_ingot")
		if bars >= 2:
			break
	if bars < 2:
		return "the refinery made %d bars from %s" % [bars, sb.hold]
	main.call("_gather_save")
	var saved: Dictionary = (main.get("save") as SaveData).ships.filter(func(d: Dictionary) -> bool: return int(d.sid) == sb.sid)[0]
	var back := SaveData.parse((main.get("save") as SaveData).to_json())
	if back.error != "" or not (back.data as SaveData).ships.any(func(d: Dictionary) -> bool: return d.hold == saved.hold and not d.hold.is_empty()):
		return "the hold didn't survive a save: %s" % [back.error]
	main.call("do_op", {"op": "unboard", "sid": sb.sid})
	await tree.physics_frame
	var before := player.inventory.duplicate()
	var held := sb.hold.duplicate()
	main.call("_on_hold_picked", sb, "take")
	if not sb.hold.is_empty() or player.inventory != Inventory.merge(before, held):
		return "taking the hold left %s in it" % [sb.hold]
	return ""
