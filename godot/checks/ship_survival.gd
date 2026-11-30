## Ship survival in the real game, on the airless moon: flying a ship with no air drains the suit; with an
## oxygen tank the cockpit keeps it topped up from the tank instead. A turret with bolts in the hold shoots
## a crawler that comes near; a block broken by something other than a grinder leaves scrap in the hold;
## and a welder mends a worn block for plates. With another player by the ship and me far off, the
## turret still shoots for them.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var at := player.global_position + Vector3(30, 0, 30)
	var sb := ShipBody.new()
	sb.position = Vector3(at.x, gen.height(at.x, at.z) + 2.0, at.z)
	sb.ship.add(Vector3i.ZERO, "cockpit", 4)
	sb.ship.add(Vector3i(1, 0, 0), "cargo", 4)
	sb.ship.add(Vector3i(-1, 0, 0), "turret", 4)
	sb.ship.add(Vector3i(0, 0, 1), "light", 4)
	sb.ship.add(Vector3i(0, 0, -1), "heavy_armor", 4)
	# Turrets draw power: a reactor runs them.
	sb.ship.add(Vector3i(1, 1, 0), "reactor", 4)
	sb.tank = 0.0
	main.call("_add_ship", sb)
	player.global_position = sb.global_position + Vector3(0, 0, 6)
	await tree.physics_frame
	# No air aboard: the suit drains in the cockpit.
	main.call("do_op", {"op": "board", "sid": sb.sid})
	player.vitals.oxygen = 60.0
	await tree.create_timer(1.5).timeout
	if player.vitals.oxygen >= 60.0:
		return "the suit didn't drain flying a ship with no air (%.1f)" % player.vitals.oxygen
	main.call("do_op", {"op": "unboard", "sid": sb.sid})
	# An oxygen tank, full: the cockpit tops the suit up from it.
	main.call("do_op", {"op": "ship_place", "sid": sb.sid, "cell": [0, 1, 0], "kind": "oxygen_tank", "dir": 4})
	await tree.physics_frame
	if not sb.ship.has("oxygen_tank"):
		return "couldn't fit an oxygen tank"
	sb.tank = sb.ship.air_capacity()
	main.call("do_op", {"op": "board", "sid": sb.sid})
	player.vitals.oxygen = 40.0
	await tree.create_timer(1.5).timeout
	if player.vitals.oxygen <= 40.0 or sb.tank >= sb.ship.air_capacity():
		return "the oxygen tank didn't feed the suit (suit %.1f, tank %.1f of %.1f)" % [player.vitals.oxygen, sb.tank, sb.ship.air_capacity()]
	if not (main.get("hud") as Node).call("rover_tank_text").begins_with("CABIN AIR"):
		return "the HUD doesn't show the cabin air"
	main.call("do_op", {"op": "unboard", "sid": sb.sid})
	# A turret with bolts in the hold shoots a crawler.
	sb.hold = {"iron_bolt": 10}
	var c: Creature = main.call("spawn_creature", "crawler", sb.global_position + Vector3(-14, 0, 0))
	var hp := c.hp
	for i in 40:
		await tree.create_timer(0.25).timeout
		if c.hp < hp or c.state == Creature.State.DEAD:
			break
	if c.hp >= hp and c.state != Creature.State.DEAD:
		return "the turret never hit the crawler (bolts left %d)" % Inventory.count(sb.hold, "iron_bolt")
	if Inventory.count(sb.hold, "iron_bolt") >= 10:
		return "the turret fired without spending bolts"
	# A block broken by a crash leaves scrap in the hold.
	sb.damage(Vector3i(0, 0, 1), 9999.0)
	if Inventory.count(sb.hold, "scrap_metal") < 1:
		return "a broken block left no scrap: %s" % [sb.hold]
	# A welder mends a worn block for plates.
	sb.damage(Vector3i(0, 0, -1), 250.0)
	player.inventory = Inventory.merge(player.inventory, {"welder": 1, "plate": 5})
	main.call("_weld", sb, Vector3i(0, 0, -1), sb.global_position, Vector3.UP)
	await tree.physics_frame
	if sb.wear.has(Vector3i(0, 0, -1)) or Inventory.count(player.inventory, "plate") != 2:
		return "welding left wear %s and %d plates" % [sb.wear, Inventory.count(player.inventory, "plate")]
	# Another player (a stand-in for a guest's state) stands by the ship while I'm far away: the
	# authority still runs its turret for them.
	if is_instance_valid(c) and c.state != Creature.State.DEAD:
		c.take_hit(c.hp + 1.0, c.global_position, 1.0)
	var save: SaveData = main.get("save")
	Net.others[99] = {"pos": sb.global_position + Vector3(0, 0, 6), "yaw": 0.0, "loop": 0, "air": false, "body": save.body,
		"mv": ["", 0, 0, 0.0, 0.0], "guard": false, "lamp": false, "shield": "", "suit": ""}
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = sb.global_position + Vector3(300, 0, 0)
	for i in 3:
		await tree.process_frame
	if not (main.get("_puppets") as Dictionary).has(99):
		return "the stand-in player was never drawn"
	sb.hold = {"iron_bolt": 10}
	var far_c: Creature = main.call("spawn_creature", "crawler", sb.global_position + Vector3(-14, 0, 0))
	var far_hp := far_c.hp
	for i in 40:
		await tree.create_timer(0.25).timeout
		if far_c.hp < far_hp or far_c.state == Creature.State.DEAD:
			break
	Net.others.erase(99)
	if far_c.hp >= far_hp and far_c.state != Creature.State.DEAD:
		return "the turret stayed idle by another player with me far off (bolts left %d)" % Inventory.count(sb.hold, "iron_bolt")
	return ""
