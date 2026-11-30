## A station's terminal in the real game: a station with no cockpit takes hydrogen cells from the pack
## through its panel; its station assembler, told what to make there, makes plate from the ingots in its
## cargo while its reactor powers it; and a small ship docked at its port loads plate from the station's
## cargo through its own cargo panel.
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
	station.ship.add(Vector3i(2, 0, 0), "station_assembler")
	station.ship.add(Vector3i(2, 1, 0), "reactor", 4)
	station.hold = {"iron_ingot": 10}
	var small := ShipBody.new()
	small.position = station.position - Vector3(big * 0.5 + Ship.BLOCK * 1.5 + 0.1, 0, 0)
	small.ship.add(Vector3i(0, 0, 0), "cockpit")
	small.ship.add(Vector3i(1, 0, 0), "connector")
	small.ship.add(Vector3i(-1, 0, 0), "cargo")
	main.call("_add_ship", station)
	main.call("_add_ship", small)
	player.global_position = station.position + Vector3(0, 0, big * 1.5)
	await tree.create_timer(1.0).timeout
	# The station has no cockpit: its panel loads hydrogen cells.
	player.inventory = Inventory.merge(player.inventory, {"hydrogen_cell": 3})
	main.call("_on_hold_picked", station, "h2")
	if station.h2 < 3.0 * Main.HYDROGEN_PER_CELL - 1.0 or Inventory.count(player.inventory, "hydrogen_cell") != 0:
		return "the station's panel didn't load hydrogen cells: tanks %s, pack cells %d" % [station.h2, Inventory.count(player.inventory, "hydrogen_cell")]
	# Its assembler makes plate from the cargo's ingots.
	main.call("_on_hold_picked", station, "make=plate")
	if station.assembly != "plate":
		return "choosing plate at the station's panel set its assembler to '%s'" % station.assembly
	await tree.create_timer(Ship.ASSEMBLE_SECONDS + 0.5).timeout
	if Inventory.count(station.hold, "plate") < 2 or Inventory.count(station.hold, "iron_ingot") > 9:
		return "the station assembler made nothing in a cycle: %s (power share %s)" % [station.hold, station.power_share]
	# A small ship docked at the port loads the plate from the station's cargo.
	if main.call("_station_of", small) != station:
		return "the small ship by the docking port isn't counted as at the station"
	var plate := Inventory.count(station.hold, "plate")
	main.call("_on_hold_picked", small, "load=plate")
	if Inventory.count(small.hold, "plate") != plate or Inventory.count(station.hold, "plate") != 0:
		return "loading plate from the station moved wrong: ship %s, station %s" % [small.hold, station.hold]
	return ""
