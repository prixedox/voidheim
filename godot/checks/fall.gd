## Falls in the real game: a jump on flat ground costs nothing; a 10 m drop hurts but leaves you standing;
## a 25 m drop kills.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var ground := gen.height(60.0, 0.0)
	player.global_position = Vector3(60, ground + 0.3, 0)
	await tree.create_timer(0.5).timeout
	player.velocity.y = VoidPlayer.JUMP_VELOCITY
	await tree.create_timer(1.2).timeout
	if player.vitals.health < 100.0:
		return "a jump cost %.0f health" % (100.0 - player.vitals.health)
	player.global_position = Vector3(60, ground + 10.0, 0)
	player.velocity = Vector3.ZERO
	await tree.create_timer(1.8).timeout
	if player.vitals.health >= 100.0 or player.dead:
		return "a 10 m drop left health %.0f, dead %s" % [player.vitals.health, player.dead]
	player.vitals.health = 100.0
	player.global_position = Vector3(60, ground + 25.0, 0)
	player.velocity = Vector3.ZERO
	await tree.create_timer(2.5).timeout
	if not player.dead:
		return "a 25 m drop left the pilot alive at %.0f" % player.vitals.health
	return ""
