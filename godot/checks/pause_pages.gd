## The pause menu's pages in the real game: Controls lists every action, with its key or mouse button as
## bound right now and the pad control unless it is keyboard-only; Suit display names every HUD readout;
## closing the menu closes the page.
extends RefCounted

const CONTROLS := preload("res://game/controls.gd")


func run(main: Node) -> String:
	var tree := main.get_tree()
	var pause: PauseMenu = main.get("pause")
	await tree.process_frame
	pause.toggle()
	pause.show_page("controls")
	await tree.process_frame
	var named := {}
	for row: PackedStringArray in pause.page_rows.slice(1):
		named[row[0]] = row
	for action: String in CONTROLS.ACTIONS:
		var row: Variant = named.get(CONTROLS.ACTIONS[action].name)
		if row == null:
			return "the controls page leaves out %s" % action
		if (row as PackedStringArray)[1] == "":
			return "the controls page shows no key for %s" % action
		if (row as PackedStringArray)[2] == "" and action not in CONTROLS.KEYBOARD_ONLY:
			return "the controls page shows no pad control for %s" % action
	if not (named[CONTROLS.ACTIONS.interact.name] as PackedStringArray)[1].contains("E"):
		return "interact shows as %s, not E" % named[CONTROLS.ACTIONS.interact.name][1]
	var grid: GridContainer = pause.get("_page_grid")
	if grid.get_child_count() - grid.get_children().filter(func(c: Node) -> bool: return c.is_queued_for_deletion()).size() != pause.page_rows.size() * 3:
		return "the controls grid doesn't hold the page's rows"
	pause.show_page("suit")
	var heads := pause.page_rows.map(func(r: PackedStringArray) -> String: return r[0])
	for readout: String in ["HP", "STA", "O2", "HEAT / COOL", "BASE AIR", "TRAUMA ×n", "LEAK×n"]:
		if not heads.has(readout):
			return "the suit display page leaves out %s (rows %s)" % [readout, heads]
	pause.toggle()
	if pause.page != "" or (pause.get("_page_box") as Control).visible:
		return "closing the pause menu left the %s page open" % pause.page
	return ""
