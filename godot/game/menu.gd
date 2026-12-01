## The title screen: the world itself behind it at dusk, and down the left the suit's own menu: continue,
## a new world (with how harsh it is), load (the world in play or one set aside), playing together,
## settings, credits, quit. Pages fade into each other; Esc
## goes back. Screenshot and check runs, and --host / --join on the command line, go straight into the
## game (except `--capture=menu` and `--check=menu`, which want this screen).
extends Control

const MAIN := "res://game/main.tscn"
const SAVE_PATH := "user://outhold.save"
const FADE_S := 0.18
## Screenshot runs that want this screen, and the page each shows.
const SHOTS := {"menu": "main", "title": "main", "load": "load", "settings": "settings", "credits": "credits"}

var _join_address := LineEdit.new()
var _status := Label.new()
var _audio := Audio.new()
var _pages := {}
var _page := ""
var _cards := ButtonGroup.new()


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var direct := args.any(func(a: String) -> bool: return a == "--host" or a.begins_with("--join="))
	var showing_menu := args.has("--check=menu") or SHOTS.keys().any(func(s: String) -> bool: return args.has("--capture=" + s))
	if (Capture.active() and not showing_menu) or direct:
		get_tree().change_scene_to_file.call_deferred(MAIN)
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var s := SettingsPanel.load_settings()
	Audio.apply_volumes(s)
	SettingsPanel.apply_display(s)
	SuitTheme.install()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(TitleBackdrop.new())
	add_child(_audio)
	# The title theme, and the rest of the score rendering behind it for the game.
	var music := OutholdMusic.new()
	add_child(music)
	music.want({"cue": "title"})
	OutholdMusic.warm()
	add_child(_wash())
	var col := VBoxContainer.new()
	col.anchor_top = 0.12
	col.anchor_bottom = 0.95
	col.offset_left = 72
	col.offset_right = 72 + 460
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	var title := Label.new()
	title.text = "OUTHOLD"
	title.add_theme_font_override(&"font", SuitTheme.face(800, 12))
	title.add_theme_font_size_override(&"font_size", 78)
	title.add_theme_color_override(&"font_color", SuitTheme.TEXT)
	col.add_child(title)
	var rule := ColorRect.new()
	rule.color = SuitTheme.TRIM
	rule.custom_minimum_size = Vector2(300, 3)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(rule)
	var tag := Label.new()
	tag.text = "SURVIVE  ·  BUILD  ·  TERRAFORM  ·  FLY"
	tag.add_theme_font_override(&"font", SuitTheme.face(500, 3))
	tag.add_theme_font_size_override(&"font_size", 14)
	tag.add_theme_color_override(&"font_color", SuitTheme.DIM)
	col.add_child(tag)
	var gap := Control.new()
	gap.custom_minimum_size.y = 36
	col.add_child(gap)
	var pages := Control.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(pages)
	_status.add_theme_color_override(&"font_color", SuitTheme.TRIM)
	col.add_child(_status)
	var keys := Label.new()
	keys.text = "↑ ↓  choose     ENTER  select     ESC  back"
	keys.add_theme_font_override(&"font", SuitTheme.face(500, 2))
	keys.add_theme_font_size_override(&"font_size", 12)
	keys.add_theme_color_override(&"font_color", Color(SuitTheme.DIM, 0.7))
	col.add_child(keys)
	var main_items: Array[Control] = []
	if FileAccess.file_exists(SAVE_PATH):
		main_items.append(_item("Continue", _start))
	main_items.append(_item("New World", show_page.bind("new")))
	if not SaveSlots.scan().is_empty():
		main_items.append(_item("Load", show_page.bind("load")))
	main_items.append_array([_item("Play Together", show_page.bind("together")),
		_item("Settings", show_page.bind("settings")), _item("Credits", _show_credits), _item("Quit", func() -> void: get_tree().quit())])
	_add_page(pages, "main", main_items)
	var new_items: Array[Control] = [_heading("HOW HARSH A WORLD")]
	for mode: String in Hardship.ORDER:
		new_items.append(_card(mode))
	new_items.append_array([_item("Start", _new_world), _item("Back", show_page.bind("main"))])
	_add_page(pages, "new", new_items)
	_join_address.placeholder_text = "Host address, e.g. 192.168.1.20"
	_join_address.custom_minimum_size = Vector2(360, 40)
	_add_page(pages, "together", [_heading("PLAY TOGETHER"), _item("Host a Game (port %d)" % Net.PORT, _host), _join_address,
		_item("Join", _join), _item("Back", show_page.bind("main"))])
	var settings := SettingsPanel.new()
	settings.custom_minimum_size.x = 420
	settings.changed.connect(Audio.apply_volumes)
	_add_page(pages, "settings", [_heading("SETTINGS"), settings, _item("Back", show_page.bind("main"))])
	var load_items: Array[Control] = [_heading("WORLDS")]
	for slot: Dictionary in SaveSlots.scan().slice(0, 6):
		load_items.append(_slot_item(slot))
	load_items.append(_item("Back", show_page.bind("main")))
	_add_page(pages, "load", load_items)
	_add_page(pages, "credits", [])
	var version := Label.new()
	version.text = Version.text()
	version.anchor_left = 1.0
	version.anchor_right = 1.0
	version.anchor_top = 1.0
	version.anchor_bottom = 1.0
	version.offset_left = -260
	version.offset_right = -24
	version.offset_top = -40
	version.offset_bottom = -16
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version.add_theme_font_size_override(&"font_size", 12)
	version.add_theme_color_override(&"font_color", Color(SuitTheme.DIM, 0.7))
	add_child(version)
	show_page("main")
	_fade_in()
	Capture.shot_requested.connect(func(shot: String) -> void:
		if SHOTS.has(shot):
			if shot == "credits":
				_show_credits()
				_roll.progress = 0.3
			else:
				show_page(SHOTS[shot]))


var _roll: CreditsRoll


## The credits over the title's world; they end (or Esc) back to the menu.
func _show_credits() -> void:
	show_page("credits")
	_roll = CreditsRoll.new()
	add_child(_roll)
	_roll.finished.connect(func() -> void:
		_roll.queue_free()
		show_page("main"))


## A world to load: where and when it stands. The one in play starts as Continue does; one set aside
## swaps with it (the one in play is set aside in turn, never deleted).
func _slot_item(slot: Dictionary) -> Control:
	var path: String = SaveSlots.DIR + slot.file
	var r := SaveData.parse(FileAccess.get_file_as_string(path))
	var about := SaveSlots.describe(r.data) if r.data != null else "can't be read: %s" % r.error
	var when := "in play" if slot.live else Time.get_datetime_string_from_unix_time(int(slot.when), true)
	var item := _item("%s\n%s" % [when, about], _load_slot.bind(slot))
	item.disabled = r.data == null
	item.ready.connect(func() -> void:
		item.add_theme_font_size_override(&"font_size", 15)
		item.custom_minimum_size = Vector2(440, 58))
	return item


func _load_slot(slot: Dictionary) -> void:
	if not slot.live:
		if FileAccess.file_exists(SAVE_PATH):
			var aside := "%s.old-%d" % [SAVE_PATH, Time.get_unix_time_from_system()]
			var err := DirAccess.rename_absolute(SAVE_PATH, aside)
			if err != OK:
				_status.text = "Could not set the world in play aside (%s); nothing changed." % error_string(err)
				return
		var err2 := DirAccess.rename_absolute(SaveSlots.DIR + slot.file, SAVE_PATH)
		if err2 != OK:
			_status.text = "Could not load that world (%s)." % error_string(err2)
			return
	_start()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _page != "main":
		if is_instance_valid(_roll):
			_roll.queue_free()
		show_page("main")
		get_viewport().set_input_as_handled()


## Bring up page `page_name`, fading the one showing out, and put focus on its first control.
func show_page(page_name: String) -> void:
	_status.text = ""
	for name: String in _pages:
		var p: Control = _pages[name]
		if name == page_name:
			p.visible = true
			p.modulate.a = 0.0
			p.create_tween().tween_property(p, "modulate:a", 1.0, FADE_S)
		else:
			p.visible = false
	_page = page_name
	var first := _first_focusable(_pages[page_name])
	if first != null:
		first.grab_focus()


## The page showing now.
func page() -> String:
	return _page


func _add_page(parent: Control, page_name: String, items: Array[Control]) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.visible = false
	for item in items:
		box.add_child(item)
	parent.add_child(box)
	_pages[page_name] = box


func _item(label: String, on_press: Callable) -> MenuItem:
	var item := MenuItem.new(label, func() -> void:
		_audio.ui("ui_select")
		on_press.call())
	item.ticked.connect(_audio.ui.bind("ui_tick"))
	return item


func _heading(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", SuitTheme.face(700, 4))
	l.add_theme_font_size_override(&"font_size", 15)
	l.add_theme_color_override(&"font_color", SuitTheme.TRIM)
	return l


## One Hardship mode as a card to pick: its name, and what death costs there.
func _card(mode: String) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = _cards
	b.button_pressed = mode == Hardship.DEFAULT
	b.text = "%s\n%s" % [Hardship.MODES[mode].name.to_upper(), Hardship.MODES[mode].about]
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(440, 76)
	b.add_theme_stylebox_override(&"normal", SuitTheme.panel(Color(SuitTheme.INK, 0.6), 2))
	b.add_theme_stylebox_override(&"hover", SuitTheme.panel(Color(SuitTheme.TRIM, 0.12), 3))
	b.add_theme_stylebox_override(&"pressed", SuitTheme.panel(Color(SuitTheme.TRIM, 0.22), 5))
	b.add_theme_stylebox_override(&"hover_pressed", SuitTheme.panel(Color(SuitTheme.TRIM, 0.26), 5))
	b.add_theme_font_size_override(&"font_size", 15)
	b.toggled.connect(func(on: bool) -> void:
		if on:
			_audio.ui("ui_tick")
			Main.new_world_difficulty = mode)
	b.mouse_entered.connect(b.grab_focus)
	return b


func _first_focusable(node: Node) -> Control:
	for c in node.get_children():
		if c is Control and (c as Control).focus_mode == Control.FOCUS_ALL and (c as Control).visible:
			return c
		var deeper := _first_focusable(c)
		if deeper != null:
			return deeper
	return null


## A dark wash down the left, so the menu reads over the lit plain.
func _wash() -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0.01, 0.012, 0.016, 0.88))
	g.set_color(1, Color(0.01, 0.012, 0.016, 0.0))
	g.add_point(0.55, Color(0.01, 0.012, 0.016, 0.55))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_to = Vector2(1, 0)
	tex.width = 256
	tex.height = 4
	var wash := TextureRect.new()
	wash.texture = tex
	wash.stretch_mode = TextureRect.STRETCH_SCALE
	wash.anchor_bottom = 1.0
	wash.anchor_right = 0.62
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return wash


func _fade_in() -> void:
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	var t := black.create_tween()
	t.tween_property(black, "color:a", 0.0, 0.9).set_delay(0.2)
	t.tween_callback(black.queue_free)


func _host() -> void:
	if Net.host() == OK:
		_start()
	else:
		_status.text = "Could not host on port %d." % Net.PORT


func _join() -> void:
	var address := _join_address.text.strip_edges()
	if address == "":
		_status.text = "Type the host's address first."
	elif Net.join(address) == OK:
		_status.text = "Joining %s…" % address
		_start()
	else:
		_status.text = "Could not reach %s." % address


## A fresh world with a new seed; the old save is set aside, never deleted.
func _new_world() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var aside := "%s.old-%d" % [SAVE_PATH, Time.get_unix_time_from_system()]
		var err := DirAccess.rename_absolute(SAVE_PATH, aside)
		if err != OK:
			_status.text = "Could not set the old save aside (%s); nothing changed." % error_string(err)
			return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	Main.new_world_seed = rng.randi_range(1, 1999999999)
	_start()


func _start() -> void:
	get_tree().change_scene_to_file(MAIN)
