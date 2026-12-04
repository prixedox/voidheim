## Vault guards in the real game: down in a Holder vault the world's walkers stand guard in its rooms, on
## the vault's floor 30 m under the ground (not on the land above); one killed stays dead, so coming back
## down brings only the others.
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
	var save: SaveData = main.get("save")
	player.global_position = Vector3(v.x + 1.0, gen.height(v.x, v.z) + 0.5, v.z)
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	main.call("interact")
	if (main.call("_in_vault") as Dictionary).is_empty():
		return "the hatch didn't take you down"
	await tree.create_timer(1.5).timeout
	var guards := _guards(main)
	if guards.size() != (v.guards as Array).size():
		return "%d guards stand in the vault, its plan has %d" % [guards.size(), (v.guards as Array).size()]
	for c: Creature in guards:
		if absf(c.global_position.y - float(v.floor)) > 0.5 or not Vaults.inside(v, c.global_position + Vector3(0, 1, 0)):
			return "guard %s stands at %s, not on the vault's floor %.1f" % [c.guard_id, c.global_position, float(v.floor)]
	# Kill one; it stays dead.
	var slain: Creature = guards[0]
	var slain_id := slain.guard_id
	slain.take_hit(100000.0, slain.global_position + Vector3(1, 0, 0), 1.0)
	await tree.process_frame
	if not save.looted.has(slain_id):
		return "a killed guard isn't remembered (%s, state %s, hp %.0f)" % [slain.kind, Creature.State.keys()[slain.state], slain.hp]
	# Up the ladder; the others go (as if they'd wandered off), then down again.
	player.global_position = Vaults.ladder(v) + Vector3(1.2, 0.3, 0)
	await tree.physics_frame
	main.call("interact")
	for c: Creature in _guards(main):
		c.queue_free()
	await tree.create_timer(1.0).timeout
	if not _guards(main).filter(func(c: Creature) -> bool: return c.state != Creature.State.DEAD).is_empty():
		return "guards stand while nobody is in the vault"
	player.global_position = Vector3(v.x + 1.0, gen.height(v.x, v.z) + 0.5, v.z)
	await tree.physics_frame
	main.call("interact")
	await tree.create_timer(1.5).timeout
	var back := _guards(main).filter(func(c: Creature) -> bool: return c.state != Creature.State.DEAD)
	if back.size() != (v.guards as Array).size() - 1 or back.any(func(c: Creature) -> bool: return c.guard_id == slain_id):
		return "back down, %d guards stand (want %d, without %s)" % [back.size(), (v.guards as Array).size() - 1, slain_id]
	return ""


func _guards(main: Node) -> Array:
	return (main.get("creatures") as Array).filter(func(c: Creature) -> bool: return is_instance_valid(c) and c.guard_id != "")
