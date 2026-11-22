## Wrecks and logs in the real game: searching a wreck gives salvage and its log once.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var wrecks: Dictionary = main.get("wrecks")
	var id: String = wrecks.keys()[0]
	var w: Wreck = wrecks[id].node
	var at := w.global_position + Vector3(4, 0, 0)
	player.global_position = Vector3(at.x, gen.height(at.x, at.z) + 0.3, at.z)
	await tree.create_timer(0.5).timeout
	var save: SaveData = main.get("save")
	main.call("interact")
	if not save.looted.has(id) or Inventory.count(player.inventory, "credits") <= 0:
		return "searching the wreck gave nothing: %s" % [player.inventory]
	if wrecks[id].log != "" and not save.logs.has(wrecks[id].log):
		return "the wreck's log wasn't found"
	var credits := Inventory.count(player.inventory, "credits")
	main.call("interact")
	if Inventory.count(player.inventory, "credits") != credits:
		return "a searched wreck gave salvage again"
	return ""
