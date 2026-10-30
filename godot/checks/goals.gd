## Goals in the real game: a new game shows the first goal; meeting it moves you on, and that's saved.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: Player = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	await tree.create_timer(1.5).timeout
	var save: SaveData = main.get("save")
	var label: Label = (main.get("hud") as Node).get("_goal")
	if save.goal != 0 or not label.text.contains(Goals.LIST[0][1]):
		return "a new game isn't on the first goal (goal %d, shown %s)" % [save.goal, label.text]
	player.inventory = Inventory.merge(player.inventory, {"stone": 3, "iron_ore": 2})
	await tree.create_timer(1.5).timeout
	if save.goal != 1 or not label.text.contains(Goals.LIST[1][1]):
		return "mining the ore didn't move on to the next goal (goal %d, shown %s)" % [save.goal, label.text]
	if (SaveData.parse(save.to_json()).data as SaveData).goal != 1:
		return "the goal reached wasn't saved"
	return ""
