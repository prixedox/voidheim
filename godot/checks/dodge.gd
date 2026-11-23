## The boost dodge in the real game: it costs stamina and air, skids the pilot about its distance, and a
## crawler's strike landing early in it does nothing; without stamina it won't fire.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.global_position = Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	for i in 30:
		await tree.physics_frame
	var start := player.global_position
	var air := player.vitals.oxygen
	if not player.try_dodge():
		return "the dodge would not fire on open ground (stamina %.0f, on floor %s)" % [player.vitals.stamina, player.is_on_floor()]
	if player.vitals.stamina > 100.0 - VoidCombat.DODGE_STAMINA + 1.0 or player.vitals.oxygen > air - VoidCombat.DODGE_AIR + 0.5:
		return "the dodge cost too little: stamina %.0f, air %.1f → %.1f" % [player.vitals.stamina, air, player.vitals.oxygen]
	var crawler: Creature = main.call("spawn_creature", "crawler", player.global_position + Vector3(2, 0, 0))
	var health := player.vitals.health
	main.call("_on_creature_struck", crawler, 20.0)
	if player.vitals.health < health:
		return "a strike early in the dodge hurt (%.0f → %.0f)" % [health, player.vitals.health]
	await tree.create_timer(VoidCombat.DODGE_SECONDS + 0.2).timeout
	var moved := Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
	if moved < VoidCombat.DODGE_DISTANCE * 0.7 or moved > VoidCombat.DODGE_DISTANCE * 1.3:
		return "the dodge skidded %.1f m, not about %.1f" % [moved, VoidCombat.DODGE_DISTANCE]
	if not player.dodging() and player.receive_hit(20.0, player.global_position + Vector3(0, 1, -2)) != VoidCombat.Outcome.HIT:
		return "after the dodge a strike still missed"
	player.vitals.stamina = 5.0
	if player.try_dodge():
		return "dodged with 5 stamina"
	return ""
