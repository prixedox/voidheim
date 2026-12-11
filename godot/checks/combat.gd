## Combat in the real game: an iron blade kills a crawler in a few blows and its drops land in the pack;
## a guard raised just in time parries a strike and stuns the attacker (a real wind-up's strike too, a
## stalker's or a diving kite's, v14 PT10); dying leaves the pack in a cache
## you can walk back to.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.global_position = Vector3(60, main.get("terrain_gen").call("height", 60.0, 0.0) + 0.3, 0)
	await tree.create_timer(0.5).timeout
	player.inventory = {"hand_drill": 1, "iron_blade": 1, "stone": 7}
	# A crawler right in front of you.
	var crawler: Creature = main.call("spawn_creature", "crawler", player.global_position + Vector3(0, 0, -2.0))
	player.view_yaw = 0.0
	var blows := 0
	while is_instance_valid(crawler) and crawler.state != Creature.State.DEAD and blows < 10:
		player.vitals.stamina = 100.0
		player.vitals.health = 100.0
		player.call("_try_swing")
		blows += 1
		await tree.create_timer(0.8).timeout
	if not is_instance_valid(crawler) or crawler.state != Creature.State.DEAD:
		return "crawler still alive after %d blows" % blows
	if Inventory.count(player.inventory, "hide") < 1:
		return "killed the crawler but no hide: %s" % [player.inventory]
	# Parry: guard up a moment before the strike lands.
	var stalker: Creature = main.call("spawn_creature", "stalker", player.global_position + Vector3(3, 0, 0))
	player.set("_guard_up", 0.1)
	main.call("_on_creature_struck", stalker, 20.0)
	if stalker.state != Creature.State.STAGGER:
		return "parry did not stun the stalker (state %d)" % stalker.state
	player.set("_guard_up", -1.0)
	# Death and the cache.
	var carried := Inventory.count(player.inventory, "stone")
	player.vitals.health = 1.0
	main.call("_on_creature_struck", stalker, 50.0)
	if not player.dead:
		return "a 50 damage strike at 1 health did not kill"
	var fell_at := player.global_position
	await tree.create_timer(3.0).timeout
	if player.dead or Inventory.count(player.inventory, "stone") != 0 or Inventory.count(player.inventory, "iron_blade") != 1:
		return "after respawn: dead=%s pack=%s" % [player.dead, player.inventory]
	player.global_position = fell_at + Vector3(0, 0.3, 0)
	await tree.create_timer(0.3).timeout
	if Inventory.count(player.inventory, "stone") != carried:
		return "cache not recovered: %s" % [player.inventory]
	# A corpse falls, then is gone: from the world and from the list of creatures alike.
	var victim: Creature = main.call("spawn_creature", "crawler", player.global_position + Vector3(30, 0, 0))
	victim.take_hit(1000.0, player.global_position, 1.0)
	await tree.create_timer(5.5).timeout
	if (main.get("creatures") as Array).any(func(c: Variant) -> bool: return not is_instance_valid(c)):
		return "a freed corpse stayed in the creature list"
	# A suit in the pack takes the edge off a blow.
	player.vitals.health = 100.0
	player.receive_hit(20.0, player.global_position + Vector3(0, 1, -2))
	var bare := 100.0 - player.vitals.health
	player.inventory = Inventory.add(player.inventory, "plated_suit", 1)
	player.vitals.health = 100.0
	player.receive_hit(20.0, player.global_position + Vector3(0, 1, -2))
	var suited := 100.0 - player.vitals.health
	if suited >= bare:
		return "a plated suit didn't soften a blow: %s with, %s without" % [suited, bare]
	stalker.queue_free()
	player.inventory = {"hand_drill": 1}
	for kind: String in ["stalker", "dust_kite"]:
		var why: String = await _parry_strike(main, player, kind)
		if why != "":
			return why
	return ""


## v14 PT10: a guard raised as a real wind-up ends parries the strike and the attacker stays stunned (a flyer
## floundering low, in a blade's reach), instead of going straight on into its recovery.
func _parry_strike(main: Node, player: VoidPlayer, kind: String) -> String:
	var tree := main.get_tree()
	var c: Creature = main.call("spawn_creature", kind, player.global_position + Vector3(0, 0, -6.0))
	player.view_yaw = 0.0
	var guarded := false
	var after := -1
	var low := false
	for i in 900:
		await tree.physics_frame
		player.vitals.health = 100.0
		player.vitals.stamina = 100.0
		if not guarded and c.state == Creature.State.WINDUP and float(c.def.windup) - float(c.get("_state_time")) < 0.1:
			player.set("_guard_up", 0.0)
			guarded = true
		elif guarded and after < 0 and c.state != Creature.State.WINDUP:
			after = c.state
		elif after == Creature.State.STAGGER and c.state == Creature.State.STAGGER:
			low = low or not c.aloft()
		if after >= 0 and (after != Creature.State.STAGGER or c.state != Creature.State.STAGGER):
			break
	player.set("_guard_up", -1.0)
	c.queue_free()
	if not guarded:
		return "a %s never wound up to strike" % kind
	if after != Creature.State.STAGGER:
		return "a parried %s went on to %s, not stunned" % [kind, Creature.State.keys()[after]]
	if not low:
		return "a parried %s was never in a blade's reach while stunned" % kind
	return ""
