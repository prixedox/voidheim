## Wrecks, logs and raids in the real game: searching a wreck gives salvage and its log once; a base with
## air draws a raid on a raiding night.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: Player = main.get("player")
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
	# A base with air, and a raiding night.
	(main.get("base") as Base).place("device:2:2", "o2_generator", gen.height(5, 5))
	player.global_position = Vector3(12, gen.height(12, 12) + 0.3, 12)
	for f in 30:
		await tree.physics_frame
	var day := 2
	while Raids.for_night(save.world_seed, day, "outhold", 0).is_empty():
		day += 1
	var before := (main.get("creatures") as Array).size()
	(main.get("sky") as SkyCycle).time = (day + 0.85) * SkyCycle.DAY_SECONDS
	main.set("_raid_day", -1)
	for f in 10:
		await tree.process_frame
	var expected := Raids.for_night(save.world_seed, day, "outhold", 0).size()
	if (main.get("creatures") as Array).size() < before + expected:
		return "no raid came on raiding night %d (creatures %d → %d, expected +%d)" % [day, before, (main.get("creatures") as Array).size(), expected]
	return ""
