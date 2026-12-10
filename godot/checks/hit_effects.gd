## Hits that read, in the real game: a light blow opens a crawler in a spray of its own blood and blinks
## it white; a heavy one splashes the ground; a light blow on a stalker's plates throws sparks; a kill
## leaves the body lying in a pool.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var splats: Splats = main.get("splats")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.global_position = Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	await tree.create_timer(0.5).timeout
	player.inventory = {"hand_drill": 1, "iron_blade": 1}
	player.view_yaw = 0.0
	var crawler: Creature = main.call("spawn_creature", "crawler", player.global_position + Vector3(0, 0, -2.0))
	crawler.process_mode = Node.PROCESS_MODE_DISABLED
	await tree.physics_frame
	main.call("_on_swung", player.camera.global_position, -player.camera.global_basis.z, false)
	var wound := _effect(main, "wound")
	if wound == null:
		return "a light blow on a crawler threw no spray"
	var drop := (wound.mesh as SphereMesh).material as StandardMaterial3D
	if not drop.albedo_color.is_equal_approx(Creatures.DEFS.crawler.blood):
		return "the crawler bled %s, not its own %s" % [drop.albedo_color, Creatures.DEFS.crawler.blood]
	if _effect(main, "sparks") != null:
		return "a blow on bare flesh threw sparks"
	if not crawler.flashing():
		return "the struck crawler didn't blink"
	# Frame by frame, not a 0.22 s timer racing the fade's tween (v14 T3: this failed once in a full run on a
	# loaded machine, and never alone). A blink that fades steps its tween every frame; 120 frames is plenty.
	for i in 120:
		if not crawler.flashing():
			break
		await tree.process_frame
	if crawler.flashing():
		return "the hit blink didn't fade"
	var before := splats.showing()
	main.call("_blow_fx", crawler, true, player.global_position)
	if splats.showing() < before + 3:
		return "a heavy blow splashed %d splats" % (splats.showing() - before)
	crawler.queue_free()
	await tree.create_timer(1.0).timeout
	var stalker: Creature = main.call("spawn_creature", "stalker", player.global_position + Vector3(0, 0, -2.4))
	stalker.process_mode = Node.PROCESS_MODE_DISABLED
	await tree.physics_frame
	main.call("_on_swung", player.camera.global_position, -player.camera.global_basis.z, false)
	if _effect(main, "sparks") == null:
		return "a light blow on a stalker's plates threw no sparks"
	stalker.process_mode = Node.PROCESS_MODE_INHERIT
	before = splats.showing()
	stalker.take_hit(10000.0, player.global_position, 1.0)
	if splats.showing() <= before:
		return "a kill left no pool"
	await tree.create_timer(5.0).timeout
	if not is_instance_valid(stalker):
		return "the body was gone 5 s after the kill"
	if stalker.get("_body_pivot").position.y < -0.05:
		return "the body sank 5 s after the kill"
	return ""


## The newest live effect emitter tagged `kind` under main, or null.
func _effect(main: Node, kind: String) -> CPUParticles3D:
	var found: CPUParticles3D = null
	for n in main.get_children():
		if n is CPUParticles3D and n.get_meta("effect", "") == kind:
			found = n
	return found
