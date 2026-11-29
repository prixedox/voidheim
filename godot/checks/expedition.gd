## Expeditions in the real game: far from air the HUD counts metres to spare and warns to turn back; a
## spare canister goes in when the suit nearly empties; an oxygen relay refills the suit; a rover's air
## tank refills the suit of whoever sits in it, and a parked rover with air counts as air to walk back to.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var hud: Hud = main.get("hud")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	# Far out on the dead moon, a little air left.
	var far := Vector3(400, gen.height(400.0, 0.0) + 0.3, 0)
	player.global_position = far
	# The player waits, unstepped, until the ground out here has collision (main looks each frame).
	await tree.process_frame
	await tree.process_frame
	for i in 900:
		await tree.physics_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.inventory = {"oxygen_canister": 1, "iron_ingot": 10, "copper_ingot": 10, "glass": 4, "ice": 10}
	player.vitals.oxygen = 30.0
	main.set("_compass_left", 0.0)
	await tree.create_timer(0.3).timeout
	var said: String = (hud.get("_message") as Label).text
	if not said.begins_with("Turn back"):
		return "400 m out on 30 air, no turn-back warning; the HUD says %s" % said
	var shown: String = (hud.get("_values").oxygen as Label).text
	if not shown.contains("NO WAY BACK"):
		return "the air readout doesn't say there's no way back: %s" % shown
	player.vitals.oxygen = Vitals.O2_DRAIN * Vitals.AIR_CRITICAL * 0.5
	await tree.create_timer(0.2).timeout
	if Inventory.count(player.inventory, "oxygen_canister") != 0 or player.vitals.oxygen < Expedition.CANISTER_AIR * 0.9:
		return "no canister went in with the suit nearly empty: pack %s, air %.1f" % [player.inventory, player.vitals.oxygen]
	# A relay beside you refills the suit.
	var key := VoidBuild.key_at("o2_relay", far + Vector3(3, 0, 0))
	main.call("do_op", {"op": "place", "key": key, "kind": "o2_relay", "y": gen.height(far.x + 3.0, far.z), "extra": {}})
	main.set("_compass_left", 0.0)
	var before := player.vitals.oxygen
	await tree.create_timer(1.0).timeout
	if not player.refill or player.vitals.oxygen <= before:
		return "the relay 3 m off didn't refill the suit (refill %s, air %.1f -> %.1f)" % [player.refill, before, player.vitals.oxygen]
	if (hud.get("_values").oxygen as Label).text.contains("spare"):
		return "refilling, the HUD still counts metres to spare"
	# Further out, a rover: sitting in it fills the suit from its tank.
	var out := far + Vector3(120, 0, 0)
	var sb := ShipBody.new()
	sb.position = Vector3(out.x, gen.height(out.x, out.z) + 2.5, out.z)
	for x in range(-1, 2):
		for z in range(-1, 2):
			sb.ship.add(Vector3i(x, 0, z), "armor")
	sb.ship.add(Vector3i(0, 1, 0), "cockpit")
	for c: Vector3i in [Vector3i(-2, 0, -1), Vector3i(2, 0, -1), Vector3i(-2, 0, 1), Vector3i(2, 0, 1)]:
		sb.ship.add(c, "wheel")
	main.call("_add_ship", sb)
	await tree.create_timer(1.0).timeout
	player.board(sb)
	sb.piloted = true
	player.vitals.oxygen = 30.0
	await tree.create_timer(1.0).timeout
	if player.vitals.oxygen < 40.0:
		return "a second in the rover didn't refill the suit (air 30 -> %.1f)" % player.vitals.oxygen
	if sb.tank >= Expedition.ROVER_TANK - 10.0:
		return "the rover's tank gave the suit air without emptying: %.1f left" % sb.tank
	if not hud.rover_tank_text().begins_with("CABIN AIR"):
		return "riding the rover, the HUD doesn't show its tank: '%s'" % hud.rover_tank_text()
	sb.tank = 0.0
	player.vitals.oxygen = 30.0
	await tree.create_timer(0.5).timeout
	if player.vitals.oxygen > 30.0:
		return "an empty rover tank still fed the suit (air 30 -> %.1f)" % player.vitals.oxygen
	# Out of it and 30 m off, the parked rover counts as air to get back to, while its tank holds any.
	main.call("do_op", {"op": "unboard", "sid": sb.sid})
	await tree.create_timer(0.5).timeout
	if hud.rover_tank_text() != "":
		return "out of the rover, the HUD still shows its tank"
	if sb.ship.blocks.size() != 14 or not sb.ship.is_rover():
		return "stepping out broke the rover: %d blocks left, rover %s" % [sb.ship.blocks.size(), sb.ship.is_rover()]
	var off := out + Vector3(0, 0, 30)
	player.global_position = Vector3(off.x, gen.height(off.x, off.z) + 0.3, off.z)
	await tree.create_timer(0.1).timeout
	player.vitals.oxygen = 40.0
	await tree.create_timer(0.2).timeout
	var without: float = main.call("_update_expedition")
	sb.tank = Expedition.ROVER_TANK
	var with: float = main.call("_update_expedition")
	if with <= without + 50.0:
		return "a parked rover full of air 30 m off didn't count as air to reach (spare %.0f m, %.0f m with it empty)" % [with, without]
	return ""
