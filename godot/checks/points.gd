## Points of interest in the real game: walking up to the nearest one stands it up, puts it on the
## compass, rouses its guards if it has any, and E searches it once for its loot. The nearest probe or
## beacon holds the world's first field note, which searching adds to the log panel.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var field: PointField = main.get("points")
	var best: Dictionary = {}
	for p in field.points:
		if best.is_empty() or Vector2(p.x, p.z).length() < Vector2(best.x, best.z).length():
			best = p
	var beside := Vector2(best.x, best.z) + Vector2.from_angle(best.yaw + PI / 2.0) * 2.5
	if best.kind == "cave_mouth":
		var front := Vector3(0, 0, 3.0).rotated(Vector3.UP, best.yaw)
		beside = Vector2(best.x + front.x, best.z + front.z)
	player.global_position = Vector3(beside.x, gen.height(beside.x, beside.y) + 0.5, beside.y)
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	await tree.create_timer(1.2).timeout
	if not field.built.has(best.id):
		return "the %s at %.0f, %.0f never stood up beside you" % [best.kind, best.x, best.z]
	var markers: Array = main.get("_compass_markers")
	if not markers.any(func(m: Dictionary) -> bool: return m.label == Points.label(best.kind)):
		return "the %s beside you isn't on the compass" % best.kind
	var guarded: Dictionary = main.get("_guarded")
	if best.guarded and not guarded.has(best.id):
		return "a guarded %s roused no guards" % best.kind
	var before: Dictionary = player.inventory.duplicate()
	main.call("interact")
	await tree.process_frame
	var save: SaveData = main.get("save")
	if not save.looted.has(best.id):
		return "E beside the %s didn't search it" % best.kind
	for item: String in Points.loot(best.id, best.kind):
		if int(player.inventory.get(item, 0)) <= int(before.get(item, 0)):
			return "searching the %s gave no %s" % [best.kind, item]
	main.call("interact")
	await tree.process_frame
	if player.inventory.hash() != Inventory.merge(before, Points.loot(best.id, best.kind)).hash():
		return "the %s gave its loot twice" % best.kind
	await tree.create_timer(0.6).timeout
	markers = main.get("_compass_markers")
	if markers.any(func(m: Dictionary) -> bool: return m.label == Points.label(best.kind) and m.at.distance_to(Vector2(best.x, best.z)) < 1.0):
		return "a searched %s stays on the compass" % best.kind
	var first: String = HolderLogs.notes_for(save.body)[0]
	var holder: Dictionary = {}
	for p in field.points:
		if p.note == first:
			holder = p
	if holder.is_empty():
		return "no probe or beacon holds the first field note %s" % first
	var by := Vector2(holder.x, holder.z) + Vector2.from_angle(holder.yaw + PI / 2.0) * 2.5
	player.global_position = Vector3(by.x, gen.height(by.x, by.y) + 0.5, by.y)
	await tree.process_frame
	await tree.process_frame
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	await tree.create_timer(1.2).timeout
	main.call("interact")
	await tree.process_frame
	if not save.logs.has(first):
		return "searching the %s didn't give its field note %s (looted %s)" % [holder.kind, first, save.looted.has(holder.id)]
	if not LogPanel._logs(save.logs).contains(HolderLogs.NOTES[first][1]):
		return "the log panel doesn't show the field note %s" % first
	return ""
