## Ship power in the real game: a refinery ship with ore in its hold and a flat battery does nothing, and
## its pilot's HUD says the ship is short of power; with the battery charged, the refinery smelts and
## drains it, the HUD shows the battery, and the charge survives a save.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var hud: Node = main.get("hud")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var at := player.global_position + Vector3(20, 0, -20)
	var sb := ShipBody.new()
	sb.position = Vector3(at.x, gen.height(at.x, at.z) + 2.0, at.z)
	sb.ship.add(Vector3i.ZERO, "cockpit", 4)
	sb.ship.add(Vector3i(1, 0, 0), "cargo", 4)
	sb.ship.add(Vector3i(-1, 0, 0), "ship_refinery", 4)
	sb.ship.add(Vector3i(0, 1, 0), "battery", 4)
	sb.hold = {"iron_ore": 10}
	main.call("_add_ship", sb)
	player.global_position = sb.global_position + Vector3(0, 0, 6)
	await tree.physics_frame
	# Flat battery, nothing making power: the refinery stands idle and the HUD says so.
	main.call("do_op", {"op": "board", "sid": sb.sid})
	if player.piloting != sb:
		return "couldn't board the refinery ship"
	await tree.create_timer(Ship.REFINE_SECONDS * 1.5).timeout
	if Inventory.count(sb.hold, "iron_ingot") > 0:
		return "the refinery smelted with no power: %s" % [sb.hold]
	if hud.call("ship_power_text") != "SHIP POWER SHORT 0%":
		return "the HUD doesn't show the ship short of power: '%s'" % hud.call("ship_power_text")
	# Charged: it smelts, drawing the battery down, and the HUD shows the battery.
	var cap := sb.ship.battery_capacity()
	sb.charge = cap
	for i in 40:
		await tree.create_timer(0.5).timeout
		if Inventory.count(sb.hold, "iron_ingot") > 0:
			break
	if Inventory.count(sb.hold, "iron_ingot") == 0:
		return "the refinery never smelted on a charged battery (charge %.0f, share %s)" % [sb.charge, sb.power_share]
	if sb.charge >= cap:
		return "refining didn't draw the battery down"
	if not str(hud.call("ship_power_text")).begins_with("SHIP BATTERY"):
		return "the HUD doesn't show the battery: '%s'" % hud.call("ship_power_text")
	main.call("do_op", {"op": "unboard", "sid": sb.sid})
	await tree.create_timer(0.3).timeout
	if hud.call("ship_power_text") != "":
		return "the ship power readout stayed on foot"
	main.call("_gather_save")
	var back := SaveData.parse((main.get("save") as SaveData).to_json())
	if back.error != "" or not (back.data as SaveData).ships.any(func(d: Dictionary) -> bool: return int(d.sid) == sb.sid and absf(float(d.power) - sb.charge) < 1.0):
		return "the battery's charge didn't survive a save: %s" % [back.error]
	return ""
