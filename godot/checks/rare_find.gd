## Small surprises in the real game (v13 Z3): trips out of the air turn up a glowing find now and then,
## ahead of where you set off; E there puts it in the pack, and back in air an untaken one is gone.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var pod: Node3D = main.get("pod")
	var terrain_gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var home := pod.global_position + Vector3(1.5, 0, 0)
	var out := pod.global_position + Vector3(40, 0, 10)
	# Step out and back until a trip turns something up (the chance grows, so it comes within a dozen).
	var find: GlintFind = null
	for trip in 16:
		player.global_position = Vector3(home.x, terrain_gen.height(home.x, home.z) + 0.5, home.z)
		await tree.create_timer(0.3).timeout
		if main.get("_find") != null:
			return "a find stayed after coming back into air"
		player.global_position = Vector3(out.x, terrain_gen.height(out.x, out.z) + 0.5, out.z)
		await tree.create_timer(0.3).timeout
		find = main.get("_find")
		if find != null:
			break
	if find == null:
		return "16 trips out turned up nothing"
	var d := Vector2(find.global_position.x - out.x, find.global_position.z - out.z).length()
	if d < Finds.NEAREST - 45.0 or d > Finds.FARTHEST + 45.0:
		return "the find lies %.0f m from where the trip set off" % d
	var before := player.inventory.duplicate()
	var at := find.global_position
	player.global_position = Vector3(at.x + 1.0, terrain_gen.height(at.x + 1.0, at.z) + 0.5, at.z)
	await tree.create_timer(0.3).timeout
	main.call("interact")
	if int(main.get("finds")) != 1 or main.get("_find") != null:
		return "E by the find didn't take it"
	var got := Finds.loot(find.kind, 0).keys()
	if not got.any(func(item: String) -> bool: return Inventory.count(player.inventory, item) > Inventory.count(before, item)):
		return "the find put nothing in the pack: %s" % [player.inventory]
	return ""
