## Item icons in the real game (v13 Y1): the pack and the recipes on the crafting panel show each item's
## kind as its rendered model (tools/blender/item_icons.py), not only a drawn shape.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.inventory = {"hand_drill": 1, "stone": 12, "iron_ingot": 4, "plate": 3, "ration": 2, "fabricator_kit": 1}
	var craft: CanvasLayer = main.get("craft")
	if not craft.visible:
		craft.call("toggle")
	main.call("_refresh_craft")
	await tree.process_frame
	var icons := craft.find_children("*", "ItemIcon", true, false)
	if icons.size() < 6:
		return "the crafting panel shows %d item icons" % icons.size()
	var kinds := {}
	for icon: ItemIcon in icons:
		var kind := ItemIcon.kind_of(icon.id)
		if ItemIcon.picture(kind) == null:
			return "%s (%s) has no rendered icon" % [icon.id, kind]
		kinds[kind] = true
	if kinds.size() < 4:
		return "only %s kinds of item on show" % [kinds.keys()]
	return ""
