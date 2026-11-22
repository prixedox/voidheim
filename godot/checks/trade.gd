## The Ring Station in the real game: from orbit in a fuelled ship, docking burns a round trip of
## hydrogen and opens the market; uranium sells for credits that buy circuits.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var sb := ShipBody.new()
	sb.position = Vector3(0, gen.height(0, 0) + SolarSystem.ESCAPE_ALTITUDE + 50.0, 0)
	sb.ship.add(Vector3i.ZERO, "cockpit")
	sb.ship.add(Vector3i(1, 0, 0), "hydrogen_tank")
	sb.h2 = 4000.0
	main.call("_add_ship", sb)
	player.board(sb)
	await tree.physics_frame
	player.inventory = {"uranium_ore": 10}
	main.call("travel", "ring_station")
	var trade: TradePanel = main.get("trade")
	if not trade.visible:
		return "docking didn't open the market"
	var spent := 4000.0 - sb.h2
	if absf(spent - SolarSystem.trip_fuel("outhold", "ring_station") * 2.0) > 1.0:
		return "docking burned %s hydrogen" % spent
	trade.sell_requested.emit("uranium_ore", 10)
	trade.buy_requested.emit("circuit", 5)
	if Inventory.count(player.inventory, "circuit") != 5 or Inventory.count(player.inventory, "credits") != 250 - 180:
		return "after trading: %s" % [player.inventory]
	if (main.get("save") as SaveData).body != "outhold":
		return "docking moved you off Outhold"
	return ""
