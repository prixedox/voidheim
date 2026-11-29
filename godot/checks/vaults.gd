## Holder vaults in the real game: E at a hatch takes you down into the dark, airless entry room; the
## rooms hold you up (no falling through, no being put back on the surface); a vent scalds as it bursts;
## the terminal gives its record, the locker its salvage once; and the ladder takes you back up.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var vaults: Array = main.get("vaults")
	if vaults.is_empty():
		return "no vaults on this world"
	var v: Dictionary = vaults[0]
	player.global_position = Vector3(v.x + 1.0, gen.height(v.x, v.z) + 0.5, v.z)
	for i in 2:
		await tree.process_frame
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	main.call("interact")
	if (main.call("_in_vault") as Dictionary).is_empty():
		return "the hatch didn't take you down (at %s)" % player.global_position
	for i in 120:
		await tree.physics_frame
	if (main.call("_in_vault") as Dictionary).is_empty() or absf(player.global_position.y - float(v.floor)) > 1.0:
		return "you didn't stay standing in the vault (at %s, floor %.1f)" % [player.global_position, float(v.floor)]
	if player.breathable:
		return "the vault has air"
	# The terminal's record.
	player.global_position = Vaults.terminal(v) + Vector3(-1.2, 0.3, 0)
	await tree.physics_frame
	main.call("interact")
	var save: SaveData = main.get("save")
	if v.record != "" and not save.logs.has(v.record):
		return "the terminal didn't give its record %s" % v.record
	# The locker, once.
	player.global_position = Vaults.locker(v) + Vector3(0, 0.3, 1.4)
	await tree.physics_frame
	var before := player.inventory.duplicate()
	main.call("interact")
	if not save.looted.has(v.id) or player.inventory == before:
		return "the locker gave nothing"
	var after := player.inventory.duplicate()
	main.call("interact")
	if player.inventory != after:
		return "the locker gave twice"
	# A vent scalds while it bursts.
	if not (v.vents as Array).is_empty():
		var p: Vector2 = v.vents[0]
		var sky: Node = main.get("sky")
		var t := float(sky.get("time"))
		while not Vaults.bursting(v.id, 0, t + 0.3) or not Vaults.bursting(v.id, 0, t):
			t += 0.05
		sky.set("time", t)
		player.global_position = Vector3(p.x, float(v.floor) + 0.3, p.y)
		var hp := player.vitals.health
		for i in 20:
			await tree.process_frame
		if player.vitals.health >= hp:
			return "a bursting vent didn't scald"
	# Back up the ladder.
	player.global_position = Vaults.ladder(v) + Vector3(1.2, 0.3, 0)
	await tree.physics_frame
	main.call("interact")
	if not (main.call("_in_vault") as Dictionary).is_empty() or player.global_position.y < gen.height(v.x, v.z) - 1.0:
		return "the ladder didn't take you up"
	return ""
