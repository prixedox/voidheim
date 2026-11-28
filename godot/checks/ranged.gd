## Ranged combat in the real game: with a bolt caster and bolts, the fire key sends a bolt to the
## creature under the crosshair 15 m off; it takes damage and a bolt is spent. With no bolts, nothing flies.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var gen: Object = main.get("terrain_gen")
	player.global_position = Vector3(60, gen.call("height", 60.0, 0.0) + 0.3, 0)
	await tree.create_timer(0.5).timeout
	player.inventory = {"bolt_caster": 1}
	player.vitals.stamina = 100.0
	main.call("fire_caster")
	if main.get_children().any(func(n: Node) -> bool: return n is Bolt):
		return "a bolt flew with none carried"
	player.inventory = {"bolt_caster": 1, "iron_bolt": 5}
	var at := Vector3(60, 0, -15)
	at.y = gen.call("height", at.x, at.z)
	var target: Creature = main.call("spawn_creature", "stalker", at)
	await tree.physics_frame
	await tree.physics_frame
	var hp := target.hp
	var shots := 0
	while target.hp >= hp and shots < 3:
		var aim := target.global_position + Vector3(0, 0.6, 0)
		var eye := player.camera.global_position
		var flat := Vector2(aim.x - eye.x, aim.z - eye.z)
		player.view_yaw = atan2(-flat.x, -flat.y)
		player.view_pitch = atan2(aim.y - eye.y, flat.length())
		await tree.process_frame
		player.vitals.stamina = 100.0
		main.set("_cast_ready", 0.0)
		main.call("fire_caster")
		shots += 1
		await tree.create_timer(0.6).timeout
	if target.hp >= hp:
		return "three bolts and the stalker took nothing (hp %s)" % target.hp
	if Inventory.count(player.inventory, "iron_bolt") != 5 - shots:
		return "bolts not spent: %s after %d shots" % [player.inventory, shots]
	return ""
