## Stims in the real game: drinking Deep Breath from the craft panel raises the suit's air capacity, and
## Cold Ward halves the chill; both show on the HUD and save with the character.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	(main.get("sky") as SkyCycle).time = SkyCycle.DAY_SECONDS * 4.0
	for i in 2:
		await tree.physics_frame
		await tree.process_frame
	var chill := player.chill
	player.inventory = Inventory.merge(player.inventory, {"deep_breath": 1, "cold_ward": 1})
	main.call("_on_drink", "deep_breath")
	main.call("_on_drink", "cold_ward")
	# Vitals step on physics frames, the chill is set on process frames: wait for both.
	for i in 2:
		await tree.physics_frame
		await tree.process_frame
	if not is_equal_approx(player.vitals.max_oxygen, 130.0):
		return "Deep Breath left max air at %s" % player.vitals.max_oxygen
	if chill > 0.0 and not is_equal_approx(player.chill, chill * 0.5):
		return "Cold Ward made a chill of %s into %s" % [chill, player.chill]
	if Inventory.count(player.inventory, "deep_breath") != 0:
		return "drinking didn't use the stim"
	main.call("_gather_save")
	if not (main.get("save") as SaveData).stims.has("cold_ward"):
		return "stims didn't save"
	return ""
