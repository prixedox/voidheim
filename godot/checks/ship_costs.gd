## v14 X3: the ship build picker lists each block at the cost of the grid it would go on: a new large ship's
## (Y) costs Ship.LARGE squared times a small one's, and the picker said the small grid's.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	for i in 10:
		await tree.process_frame
	var hud: Hud = main.get("hud")
	main.set("ship_build", true)
	main.set("_ship_kind", "armor")
	for large: bool in [false, true]:
		main.set("_ship_large", large)
		main.call("_show_ship_hint")
		var grid := Ship.new()
		grid.large = large
		var takes: Dictionary = main.call("cost_of", grid.block_cost("armor"))
		var hint: String = hud.get("_raw_hint")
		var row := ""
		for line in hint.split("\n"):
			if line.contains(Ship.BLOCKS["armor"].name):
				row = line
				break
		for item: String in takes:
			if not row.contains("%d %s" % [takes[item], Items.display_name(item)]):
				return "on a %s grid the picker lists armour as '%s', not %s" % ["large" if large else "small", row, takes]
		if not hint.contains("Large-grid costs" if large else "Small-grid costs"):
			return "the picker doesn't say which grid its costs are for"
	main.set("ship_build", false)
	main.call("_show_ship_hint")
	return ""
