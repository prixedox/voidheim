## Cargo between worlds in the real game: a loaded pad on Outhold launches to Cinder; on Cinder, once the
## trip's time has passed, the cargo lands on Cinder's pad; a rocket sent back lands in Outhold's stored
## world while you're away.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var key := "fac:6:6"
	(main.get("base") as Base).place(key, "landing_pad", gen.height(13, 13) + 0.1, {"dir": 0, "dest": "cinder"})
	main.call("_factory_add", key, (main.get("base") as Base).pieces[key])
	var pad: Dictionary = (main.get("factory") as Factory).machines[Vector2i(6, 6)]
	# E on the pad opens its choices; setting it to load only ingots reaches the running factory.
	player.global_position = Vector3(16, gen.height(16, 16) + 0.3, 16)
	main.call("_use_factory", key)
	var panel: ChoicePanel = main.get("choices")
	if not panel.visible:
		return "using the pad did not open its choices"
	panel.picked.emit("filter:iron_ingot")
	panel.close()
	if pad.get("filter", "") != "iron_ingot" or (main.get("base") as Base).pieces[key].get("filter", "") != "iron_ingot":
		return "the pad's load filter didn't take: %s" % [pad.get("filter")]
	pad.input = {"iron_ingot": 80, "hydrogen_cell": 10}
	for f in 5:
		await tree.process_frame
	var save: SaveData = main.get("save")
	if save.shipments.size() != 1:
		return "no rocket launched from a loaded, fuelled pad (pad %s)" % [pad.input]
	# Fly to Cinder.
	var sb := ShipBody.new()
	sb.position = Vector3(0, gen.height(0, 0) + SolarSystem.ESCAPE_ALTITUDE + 50.0, 0)
	sb.ship.add(Vector3i.ZERO, "cockpit")
	sb.ship.add(Vector3i(1, 0, 0), "hydrogen_tank")
	sb.h2 = 4000.0
	main.call("_add_ship", sb)
	player.board(sb)
	await tree.physics_frame
	main.call("travel", "cinder")
	for i in 30:
		await tree.process_frame
	var cinder := tree.current_scene
	var cgen: TerrainGen = cinder.get("terrain_gen")
	var ckey := "fac:2:2"
	(cinder.get("base") as Base).place(ckey, "landing_pad", cgen.height(5, 5) + 0.1, {"dir": 0, "dest": ""})
	cinder.call("_factory_add", ckey, (cinder.get("base") as Base).pieces[ckey])
	var csave: SaveData = cinder.get("save")
	(cinder.get("sky") as SkyCycle).time = float(csave.shipments[0].arrive_at) + 1.0
	for f in 5:
		await tree.process_frame
	var cpad: Dictionary = (cinder.get("factory") as Factory).machines[Vector2i(2, 2)]
	if Inventory.count(cpad.output, "iron_ingot") != 80 or not csave.shipments.is_empty():
		return "cargo didn't land on Cinder's pad: pad %s, in flight %s" % [cpad, csave.shipments]
	# Send uranium home while you stay here.
	(cinder.get("base") as Base).pieces[ckey]["dest"] = "outhold"
	cpad.input = {"uranium_ore": 70, "hydrogen_cell": 10}
	for f in 5:
		await tree.process_frame
	if csave.shipments.size() != 1:
		return "Cinder's pad did not launch home: %s" % [csave.shipments]
	(cinder.get("sky") as SkyCycle).time = float(csave.shipments[0].arrive_at) + 1.0
	for f in 5:
		await tree.process_frame
	var home: SaveData = csave.worlds.get("outhold")
	if home == null or Inventory.count((home.factory_items.get(key, {}) as Dictionary).get("output", {}), "uranium_ore") != 70:
		return "uranium didn't land in Outhold's stored world: %s" % [home.factory_items if home else "no world"]
	return ""
