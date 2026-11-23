## Expeditions in the real game: far from air the HUD counts metres to spare and warns to turn back; a
## spare canister goes in when the suit nearly empties; an oxygen relay refills the suit.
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
	return ""
