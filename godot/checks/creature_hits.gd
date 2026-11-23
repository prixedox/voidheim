## Creatures react with weight, in the real game: a blow rocks the body away from where it came from, a
## stun sways it low on splayed legs, a kill drops a stalker on its side and flips a crawler on its back,
## and a badly hurt one limps slower.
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
	player.vitals.health = 1e6
	await tree.create_timer(0.5).timeout
	for side: float in [1.0, -1.0]:
		var s: Creature = main.call("spawn_creature", "stalker", player.global_position + Vector3(0, 0, -8))
		await tree.create_timer(0.3).timeout
		s.set("state", Creature.State.WANDER)
		var pivot: Node3D = s.get("_body_pivot")
		var from := s.global_position + s.global_basis.x * side * 3.0
		var top_before := pivot.global_transform * Vector3(0, 1.2, 0)
		s.take_hit(5.0, from, 1.0)
		await tree.create_timer(0.08).timeout
		var moved := pivot.global_transform * Vector3(0, 1.2, 0) - top_before
		var away := (s.global_position - from) * Vector3(1, 0, 1)
		if moved.dot(away.normalized()) < 0.05:
			return "a blow from side %s rocked the stalker %.3f m away from it" % [side, moved.dot(away.normalized())]
		s.queue_free()
		await tree.create_timer(0.3).timeout
	var dazed: Creature = main.call("spawn_creature", "stalker", player.global_position + Vector3(0, 0, -6))
	await tree.create_timer(0.3).timeout
	dazed.stun(1.2)
	await tree.create_timer(0.5).timeout
	var sway: Node3D = dazed.get("_recoil")
	if sway.position.y > -0.05 or absf(sway.rotation.x) < 0.1:
		return "a stunned stalker stands tall: sunk %.2f, head %.2f" % [sway.position.y, sway.rotation.x]
	dazed.take_hit(100000.0, dazed.global_position + dazed.global_basis.x * 3.0, 1.0)
	var crawler: Creature = main.call("spawn_creature", "crawler", player.global_position + Vector3(3, 0, -6))
	await tree.create_timer(0.3).timeout
	crawler.take_hit(100000.0, player.global_position, 1.0)
	await tree.create_timer(1.5).timeout
	var on_side := absf((dazed.get("_body_pivot") as Node3D).rotation.z)
	if absf(on_side - PI * 0.5) > 0.15:
		return "a dead stalker lies at roll %.2f, not on its side" % on_side
	var on_back := absf((crawler.get("_body_pivot") as Node3D).rotation.z)
	if on_back < PI * 0.8:
		return "a dead crawler lies at roll %.2f, not on its back" % on_back
	var hurt: Creature = main.call("spawn_creature", "crawler", player.global_position + Vector3(0, 0, -12))
	await tree.create_timer(0.3).timeout
	hurt.hp = hurt.max_hp * 0.2
	hurt.set("state", Creature.State.CHASE)
	await tree.physics_frame
	await tree.physics_frame
	var pace := Vector2(hurt.velocity.x, hurt.velocity.z).length()
	if absf(pace - float(hurt.def.speed) * Creatures.LIMP_SPEED) > 0.2:
		return "a badly hurt crawler chases at %.2f m/s, not %.2f" % [pace, float(hurt.def.speed) * Creatures.LIMP_SPEED]
	return ""
