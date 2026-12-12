## v14 PT18: F in the real game eats the food you carry, and F again while that meal lasts says you are still
## eating it (with more of it in the pack it said there was nothing new to eat and to go and cook meat).
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.inventory = Inventory.merge(player.inventory, {"ration": 3})
	var first := await _press(main, "eat")
	if not player.meals.has("ration") or Inventory.count(player.inventory, "ration") != 2:
		return "F didn't eat a ration: meals %s, said \"%s\"" % [player.meals, first]
	var again := await _press(main, "eat")
	if Inventory.count(player.inventory, "ration") != 2:
		return "F ate a second ration while the first lasts"
	if not again.contains("still eating a Crawler Ration"):
		return "F again with rations left said \"%s\"" % again
	return ""


## Press `action` as a key does; returns the HUD's message line after it.
func _press(main: Node, action: String) -> String:
	var tree := main.get_tree()
	var label := main.get("hud").get("_message") as Label
	label.text = ""
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		Input.parse_input_event(ev)
		await tree.process_frame
		await tree.process_frame
	return label.text
