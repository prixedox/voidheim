## The first boss, in the real game: the Rift Queen sleeps through a dead moon; warming it to Thin Haze
## wakes her and puts a beam over her lair; E there brings her up; she calls crawlers; cut down, she
## drops her gland and stays dead; a ration feeds you.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var altar: Altar = (main.get("altars") as Dictionary).get("queen")
	if altar == null:
		return "no altar for the queen"
	var at := altar.global_position + Vector3(2.5, 0, 0)
	player.global_position = Vector3(at.x, gen.height(at.x, at.z) + 0.5, at.z)
	for f in 120:
		await tree.process_frame
	player.inventory = {"hand_drill": 1, "cobalt_blade": 1}
	main.set("planet", {"heat": 0.0, "pressure": 0.0, "oxygen": 0.0, "biomass": 0.0})
	main.call("interact")
	if main.get("boss") != null or altar.is_awake():
		return "the queen rose on a dead moon"
	main.set("planet", {"heat": 300.0, "pressure": 300.0, "oxygen": 100.0, "biomass": 0.0})
	main.set("_compass_left", 0.0)
	await tree.process_frame
	await tree.process_frame
	if not altar.is_awake():
		return "Thin Haze didn't wake the queen (no beam over her lair)"
	main.call("interact")
	# v12: E starts the rite; the queen breaks out of the ground when it ends.
	if main.get("rite_boss") != "queen":
		return "E at the woken lair didn't start the rite"
	await tree.create_timer(Bosses.RITE + 0.5).timeout
	var queen: Creature = main.get("boss")
	if queen == null:
		return "the rite at the woken lair didn't bring the queen up"
	if not main.get_children().any(func(n: Node) -> bool: return n is BossBrain):
		return "the queen rose without her fight's brain (BossBrain)"
	# v14 PT14: her bar shows in her arena, not across the moon: fallen and woken at the pod, it stayed up.
	await tree.process_frame
	var bar: Control = (main.get("hud") as Node).get("_boss_box")
	if not bar.visible:
		return "the queen's bar isn't up beside her"
	var back := player.global_position
	var pod: Vector3 = (main.get("pod") as Node3D).global_position
	player.global_position = Vector3(pod.x + 4.0, gen.height(pod.x + 4.0, pod.z + 4.0) + 0.3, pod.z + 4.0)
	await tree.process_frame
	await tree.process_frame
	if bar.visible:
		return "the queen's bar is still up at the pod, %.0f m from her lair" % Vector2(pod.x, pod.z).distance_to(Vector2(altar.global_position.x, altar.global_position.z))
	player.global_position = back
	await tree.process_frame
	await tree.process_frame
	if not bar.visible:
		return "the queen's bar didn't come back in her arena"
	# v14 PT14: maddened in her last phase she strikes quicker, but winds up no quicker than a boss's floor.
	queen.hp = queen.max_hp * 0.25
	await tree.physics_frame
	await tree.physics_frame
	if float(queen.def.windup) < Creatures.MIN_BOSS_WINDUP:
		return "the queen's last phase winds up in %.2f s, under a boss's %.2f" % [queen.def.windup, Creatures.MIN_BOSS_WINDUP]
	var blows := 0
	while is_instance_valid(queen) and queen.state != Creature.State.DEAD and blows < 60:
		# Keep beside her and facing her; stay alive.
		var to := queen.global_position - player.global_position
		player.view_yaw = atan2(-to.x, -to.z)
		if Vector2(to.x, to.z).length() > 2.5:
			var stand := queen.global_position - Vector3(to.x, 0, to.z).normalized() * 2.4
			player.global_position = Vector3(stand.x, gen.height(stand.x, stand.z) + 0.3, stand.z)
		player.vitals.health = player.vitals.max_health
		player.vitals.stamina = player.vitals.max_stamina
		player.call("_try_swing")
		blows += 1
		await tree.create_timer(0.75).timeout
	if not is_instance_valid(queen) or queen.state != Creature.State.DEAD:
		return "queen alive after %d blows (hp %s)" % [blows, queen.hp if is_instance_valid(queen) else "?"]
	if not (main.get("defeated") as Dictionary).has("queen"):
		return "queen not marked defeated"
	if Inventory.count(player.inventory, "queen_gland") != 1:
		return "no gland: %s" % [player.inventory]
	main.call("interact")
	if main.get("boss") != null:
		return "a beaten queen rose again"
	player.inventory["ration"] = 1
	if player.eat() != "ration" or player.meals.is_empty():
		return "eating a ration did nothing"
	await tree.physics_frame
	await tree.physics_frame
	if player.vitals.max_health <= 100.0:
		return "a meal did not raise max health"
	return ""
