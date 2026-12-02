## Fair loss in the real game (v13 Z5): a fall drops the pack where you fell; it keeps a little colour round
## it in the grey, and walking back to it takes it all back as a small victory, counted in the journal.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var save: SaveData = main.get("save")
	var fx: BreathFx = main.get("breath_fx")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.global_position = Vector3(60, gen.height(60.0, 40.0) + 0.3, 40)
	await tree.create_timer(0.3).timeout
	player.inventory = {"hand_drill": 1, "stone": 9, "iron_ore": 4}
	player.vitals.health = 1.0
	player.receive_hit(1000.0, player.global_position + Vector3(0, 1, -2))
	await tree.create_timer(3.5).timeout
	var caches: Array = main.get("caches")
	if caches.size() != 1:
		return "the fall dropped %d packs" % caches.size()
	var pack: Cache = caches[0]
	var at := Vector2(pack.global_position.x, pack.global_position.z)
	var drawn: Array = fx.material_override.get_shader_parameter("spots")
	if not drawn.any(func(s: Vector4) -> bool: return Vector2(s.x, s.y).distance_to(at) < 0.5 and s.z == Breath.PACK_RADIUS):
		return "the dropped pack has no colour round it"
	var recovered := int(save.stats.get("recovered", 0.0))
	player.global_position = pack.global_position + Vector3(0.5, 0.3, 0)
	await tree.create_timer(1.0).timeout
	if not (main.get("caches") as Array).is_empty():
		return "walking up to the pack didn't take it"
	if int(main.get("recoveries")) != 1 or int(save.stats.get("recovered", 0.0)) != recovered + 1:
		return "taking the pack back wasn't marked (recoveries %d)" % int(main.get("recoveries"))
	if Inventory.count(player.inventory, "stone") != 9:
		return "the pack's things didn't come back: %s" % [player.inventory]
	return ""
