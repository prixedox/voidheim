## Ship power in the real game: a flat lander with no machines doesn't cry short of power (its HUD shows the
## battery); a refinery ship with ore in its hold and a flat battery does nothing, its pilot's HUD says the
## ship is short of power and a one-time hint says what to build; with the battery charged, the refinery
## smelts and drains it, the HUD shows the battery, and the charge survives a save. In a dust storm the
## ship's solar panels make what the base's do: the storm-cut share.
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
	var save: SaveData = main.get("save")
	var sky: SkyCycle = main.get("sky")
	var i_told := save.told.find("ship_power")
	if i_told >= 0:
		save.told.remove_at(i_told)
	# A flat lander, cockpit and battery: short of power, but nothing at work slows, so no warning.
	var lat := player.global_position + Vector3(-20, 0, -20)
	var lander := ShipBody.new()
	lander.position = Vector3(lat.x, gen.height(lat.x, lat.z) + 2.0, lat.z)
	lander.ship.add(Vector3i.ZERO, "cockpit", 4)
	lander.ship.add(Vector3i(0, 1, 0), "battery", 4)
	main.call("_add_ship", lander)
	player.global_position = lander.global_position + Vector3(0, 0, 6)
	await tree.physics_frame
	main.call("do_op", {"op": "board", "sid": lander.sid})
	if player.piloting != lander:
		return "couldn't board the lander"
	await tree.create_timer(0.5).timeout
	if lander.power_share >= 1.0:
		return "the flat lander's cockpit was powered (share %s)" % lander.power_share
	if hud.call("ship_power_text") != "SHIP BATTERY 0%":
		return "a flat lander with no machines shows '%s', not its battery" % hud.call("ship_power_text")
	if save.told.has("ship_power"):
		return "the ship power hint came for a lander with no machines"
	main.call("do_op", {"op": "unboard", "sid": lander.sid})
	await tree.create_timer(0.3).timeout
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
	var tips: Array = [hud.call("tip_showing")] + (hud.get("_tips") as Array)
	if not save.told.has("ship_power") or not tips.any(func(t: String) -> bool: return t.contains("Ship Solar Panel")):
		return "no hint said what to build for a ship short of power (tips %s)" % [tips]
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
	# A dust storm at midday: a solar ship with nothing drawing charges at the storm-cut rate, as base solar.
	var planet: Dictionary = main.get("planet")
	var w := 1
	while not VoidWeather.storm_window(save.world_seed, w, planet) or SkyCycle.daylight_at((w + 0.5) * VoidWeather.WINDOW, save.body) < 1.0:
		w += 1
		if w > 5000:
			return "no dust storm at noon in this world"
	var sat := player.global_position + Vector3(-20, 0, 20)
	var sun_ship := ShipBody.new()
	sun_ship.position = Vector3(sat.x, gen.height(sat.x, sat.z) + 2.0, sat.z)
	for i in 4:
		sun_ship.ship.add(Vector3i(i, 0, 0), "ship_solar", 4)
	sun_ship.ship.add(Vector3i(0, 1, 0), "battery", 4)
	main.call("_add_ship", sun_ship)
	sky.time = (w + 0.5) * VoidWeather.WINDOW
	await tree.physics_frame
	var full := sun_ship.ship.power_made(1.0)
	var t0 := Time.get_ticks_msec()
	var c0 := sun_ship.charge
	await tree.create_timer(2.0).timeout
	var rate := (sun_ship.charge - c0) / ((Time.get_ticks_msec() - t0) / 1000.0)
	var storm := VoidWeather.storm(save.world_seed, sky.time, planet)
	if storm < 0.99:
		return "the storm isn't blowing mid-window: %s" % storm
	if rate > full * 0.5 or rate < full * (1.0 - VoidWeather.STORM_SOLAR_LOSS) * 0.6:
		return "in a full storm at noon the ship's panels charge at %.1f kW of %.1f clear (expected about %.1f)" % [rate, full, full * (1.0 - VoidWeather.STORM_SOLAR_LOSS)]
	return ""
