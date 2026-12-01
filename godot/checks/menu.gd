## The title screen in its house style: the suit theme is on, the world stands behind it with its own
## camera, every page comes up with something focused, a focused item shows its trim and ticks, Esc goes
## back, and picking a Hardship card sets the new world's.
extends RefCounted


func run(menu: Node) -> String:
	var tree := menu.get_tree()
	await tree.create_timer(1.0).timeout
	if not SuitTheme.installed() or ThemeDB.get_default_theme().default_font != SuitTheme.face(500):
		return "the suit theme isn't the default"
	var cam := menu.get_viewport().get_camera_3d()
	if cam == null or not cam.is_inside_tree():
		return "no backdrop camera behind the title"
	var audio: Audio = menu.get("_audio")
	for page: String in ["main", "new", "together", "settings"]:
		menu.call("show_page", page)
		await tree.process_frame
		var focus := menu.get_viewport().gui_get_focus_owner()
		if focus == null or not focus.is_visible_in_tree():
			return "page %s comes up with nothing focused" % page
		if page != "main":
			var esc := InputEventAction.new()
			esc.action = "ui_cancel"
			esc.pressed = true
			Input.parse_input_event(esc)
			await tree.process_frame
			await tree.process_frame
			if menu.call("page") != "main":
				return "Esc on %s left the menu on %s" % [page, menu.call("page")]
	var items := menu.find_children("*", "MenuItem", true, false)
	var second: MenuItem = null
	for it: MenuItem in items:
		if it.is_visible_in_tree() and it != menu.get_viewport().gui_get_focus_owner():
			second = it
			break
	var ticks := int(audio.heard.get("ui_tick", 0))
	second.grab_focus()
	await tree.create_timer(MenuItem.SLIDE_S + 0.05).timeout
	if not second.lit():
		return "a focused item shows no trim"
	if int(audio.heard.get("ui_tick", 0)) <= ticks:
		return "focusing an item made no tick"
	menu.call("show_page", "new")
	var group: ButtonGroup = menu.get("_cards")
	var cards := group.get_buttons()
	# v12 T7: the cards are the new-game presets (Relaxed … Creative), each with its Hardship mode.
	if cards.size() != Hardship.PRESET_ORDER.size():
		return "%d new-world cards, not %d" % [cards.size(), Hardship.PRESET_ORDER.size()]
	var hard := Hardship.PRESET_ORDER.find("hard")
	(cards[hard] as Button).button_pressed = true
	if menu.get("_mode") != Hardship.PRESETS.hard.mode:
		return "picking Hard left the new world on %s" % menu.get("_mode")
	(cards[Hardship.PRESET_ORDER.find(Hardship.DEFAULT_PRESET)] as Button).button_pressed = true
	Main.new_world_difficulty = Hardship.DEFAULT
	return ""
