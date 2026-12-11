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
const SHOTS := {"menu": "main", "title": "main", "load": "load", "settings": "settings", "credits": "credits", "key_art": "key"}

var _join_address := LineEdit.new()
## v12 T5: the host page's world, port and player limit, and the join page's port.
var _host_world := OptionButton.new()
var _host_worlds: Array[Dictionary] = []
var _host_port: SpinBox
var _host_players: SpinBox
var _join_port: SpinBox
var _status := Label.new()
var _audio := Audio.new()
var _pages := {}
var _page := ""
var _cards := ButtonGroup.new()


## v14 J2: the parts made up front and never shown (every one when the menu hands straight on to a world,
## the custom game's when it isn't opened) go with the menu, not left over, never freed, as the game runs.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for part: Node in [_join_address, _host_world, _status, _audio, _custom, _custom_mode, _custom_drops, _seed]:
			if is_instance_valid(part) and part.get_parent() == null:
				part.free()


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
	# v13 Y2: the key image is the title with no menu on it.
	_add_page(pages, "key", [])
	_add_page(pages, "new", [_heading("A NEW WORLD"), _new_world_options(), _item("Start", _new_world), _item("Back", show_page.bind("main"))])
	_join_address.placeholder_text = "Host address, e.g. 192.168.1.20"
	_join_address.custom_minimum_size = Vector2(360, 40)
	# v12 T5: playing together opens on a host page and a join page of their own.
	_add_page(pages, "together", [_heading("PLAY TOGETHER"), _item("Host a Game", show_page.bind("host")),
		_item("Join a Game", show_page.bind("join")), _item("Back", show_page.bind("main"))])
	_host_port = _spin(Lobby.PORT_RANGE, Net.PORT)
	_host_players = _spin(Lobby.PLAYERS_RANGE, Lobby.PLAYERS_RANGE.y)
	_host_world.custom_minimum_size = Vector2(360, 40)
	if FileAccess.file_exists(SAVE_PATH):
		_host_world.add_item("The world in play")
		_host_worlds.append({"live": true})
	_host_world.add_item("A new world")
	_host_worlds.append({"new": true})
	for slot: Dictionary in SaveSlots.scan():
		if not slot.live:
			_host_world.add_item("Set aside %s" % Time.get_datetime_string_from_unix_time(int(slot.when), true))
			_host_worlds.append(slot)
	var me := Net.identity()
	var you := Label.new()
	you.text = "You play as %s (Settings to change)." % me.name
	you.add_theme_color_override(&"font_color", Lobby.color_of(me.color))
	_add_page(pages, "host", [_heading("HOST A GAME"), _labelled("World", _host_world), _labelled("Port", _host_port),
		_labelled("Players", _host_players), you, _item("Host", _host), _item("Back", show_page.bind("together"))])
	_join_address.placeholder_text = "Host address, e.g. 192.168.1.20"
	_join_address.custom_minimum_size = Vector2(360, 40)
	_join_port = _spin(Lobby.PORT_RANGE, Net.PORT)
	var join_items: Array[Control] = [_heading("JOIN A GAME"), _labelled("Address", _join_address), _labelled("Port", _join_port),
		_item("Join", _join)]
	var recent := Net.recent_hosts()
	if not recent.is_empty():
		join_items.append(_heading("RECENT"))
		for at: String in recent:
			var parts := Lobby.split_host(at)
			join_items.append(_item(at, _join_recent.bind(parts[0], parts[1])))
	join_items.append(_item("Back", show_page.bind("together")))
	_add_page(pages, "join", join_items)
	var settings := SettingsPanel.new()
	settings.custom_minimum_size.x = 420
	settings.changed.connect(Audio.apply_volumes)
	_add_page(pages, "settings", [_heading("SETTINGS"), SettingsPanel.scrolled(settings), _item("Back", show_page.bind("main"))])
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
				show_page(SHOTS[shot])
			if shot == "key_art":
				keys.visible = false
				version.visible = false
				_status.visible = false)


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
	if slot.live or _swap_in(slot):
		_start()


## Put the set-aside world `slot` in play, setting the one in play aside; false (and why) when it can't.
func _swap_in(slot: Dictionary) -> bool:
	if FileAccess.file_exists(SAVE_PATH):
		var aside := "%s.old-%d" % [SAVE_PATH, Time.get_unix_time_from_system()]
		var err := DirAccess.rename_absolute(SAVE_PATH, aside)
		if err != OK:
			_status.text = "Could not set the world in play aside (%s); nothing changed." % error_string(err)
			return false
	var err2 := DirAccess.rename_absolute(SaveSlots.DIR + slot.file, SAVE_PATH)
	if err2 != OK:
		_status.text = "Could not load that world (%s)." % error_string(err2)
		return false
	return true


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
func _card(preset: String) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = _cards
	b.button_pressed = preset == Hardship.DEFAULT_PRESET
	b.text = "%s\n%s" % [Hardship.PRESETS[preset].name.to_upper(), Hardship.PRESETS[preset].about]
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(420, 62)
	b.add_theme_stylebox_override(&"normal", SuitTheme.panel(Color(SuitTheme.INK, 0.6), 2))
	b.add_theme_stylebox_override(&"hover", SuitTheme.panel(Color(SuitTheme.TRIM, 0.12), 3))
	b.add_theme_stylebox_override(&"pressed", SuitTheme.panel(Color(SuitTheme.TRIM, 0.22), 5))
	b.add_theme_stylebox_override(&"hover_pressed", SuitTheme.panel(Color(SuitTheme.TRIM, 0.26), 5))
	b.add_theme_font_size_override(&"font_size", 15)
	b.toggled.connect(func(on: bool) -> void:
		if on:
			_audio.ui("ui_tick")
			_pick_preset(preset))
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


## Host the world picked on the host page, on its port, for its number of players.
func _host() -> void:
	var port := int(_host_port.value)
	var players := int(_host_players.value)
	if not Lobby.valid_port(port):
		_status.text = "Pick a port from %d to %d." % [Lobby.PORT_RANGE.x, Lobby.PORT_RANGE.y]
		return
	var pick: Dictionary = _host_worlds[maxi(_host_world.selected, 0)] if not _host_worlds.is_empty() else {"new": true}
	if pick.get("new", false):
		if not _fresh_world():
			return
	elif not pick.get("live", false) and not _swap_in(pick):
		return
	if Net.host(port, players) == OK:
		_start()
	else:
		_status.text = "Could not host on port %d (in use, or blocked)." % port


func _join() -> void:
	var address := _join_address.text.strip_edges()
	var port := int(_join_port.value)
	if address == "":
		_status.text = "Type the host's address first."
	elif not Lobby.valid_address(address):
		_status.text = "\"%s\" isn't an address (no port or spaces; the port has its own box)." % address
	elif Net.join(address, port) == OK:
		_status.text = "Joining %s:%d…" % [address, port]
		_start()
	else:
		_status.text = "Could not reach %s:%d." % [address, port]


func _join_recent(address: String, port: int) -> void:
	_join_address.text = address
	_join_port.value = port
	_join()


## A whole-number box over `range_of`, starting at `value`.
func _spin(range_of: Vector2i, value: int) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = range_of.x
	s.max_value = range_of.y
	s.step = 1
	s.rounded = true
	s.value = value
	s.custom_minimum_size = Vector2(160, 40)
	return s


## `control` with its name to its left, for the host and join pages.
func _labelled(label: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 110
	l.add_theme_color_override(&"font_color", SuitTheme.DIM)
	row.add_child(l)
	row.add_child(control)
	return row


## A fresh world with a new seed; the old save is set aside, never deleted.
func _new_world() -> void:
	if _fresh_world():
		_start()


## Set the world in play aside and seed a new one; false (and why on the status line) when it can't.
func _fresh_world() -> bool:
	if FileAccess.file_exists(SAVE_PATH):
		var aside := "%s.old-%d" % [SAVE_PATH, Time.get_unix_time_from_system()]
		var err := DirAccess.rename_absolute(SAVE_PATH, aside)
		if err != OK:
			_status.text = "Could not set the old save aside (%s); nothing changed." % error_string(err)
			return false
	Main.new_world_seed = _seed_value()
	Main.new_world_difficulty = _mode
	Main.new_world_tuning = _tuning.duplicate()
	return true


# --- v12 T7: the New World page: a preset (Relaxed, Standard, Hard, Custom, Creative), Custom's own
# numbers, and the world's seed (typed, or rolled).

var _mode := Hardship.PRESETS[Hardship.DEFAULT_PRESET].mode as String
var _tuning := {}
var _custom := VBoxContainer.new()
var _custom_mode := OptionButton.new()
var _custom_drops := CheckBox.new()
var _sliders := {}
var _seed := LineEdit.new()


## The page's options in a scroll box: the preset cards, Custom's numbers (shown with Custom), the seed.
func _new_world_options() -> Control:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(450, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	for preset: String in Hardship.PRESET_ORDER:
		box.add_child(_card(preset))
	# Custom: the death mode, each scale, and whether a fall drops the pack.
	_custom.visible = false
	for mode: String in Hardship.ORDER:
		_custom_mode.add_item(Hardship.MODES[mode].name)
	_custom_mode.selected = Hardship.ORDER.find(Hardship.DEFAULT)
	_custom_mode.item_selected.connect(func(i: int) -> void:
		_mode = Hardship.ORDER[i]
		_custom_drops.button_pressed = bool(Hardship.MODES[_mode].drops))
	_custom.add_child(_option_row("Death", _custom_mode))
	for key: String in Hardship.SCALE_ORDER:
		var def: Dictionary = Hardship.SCALES[key]
		var s := HSlider.new()
		s.min_value = def.min
		s.max_value = def.max
		s.step = def.step
		s.value = 1.0
		s.custom_minimum_size.x = 200
		var shown := Label.new()
		shown.text = "x1.00"
		s.value_changed.connect(func(x: float) -> void:
			shown.text = "x%.2f" % x
			_tuning[key] = x)
		var row := _option_row(def.name, s)
		row.add_child(shown)
		_sliders[key] = s
		_custom.add_child(row)
	_custom_drops.text = "A fall leaves the pack where you fell"
	_custom_drops.button_pressed = true
	_custom_drops.toggled.connect(func(on: bool) -> void: _tuning.drops = on)
	_custom.add_child(_custom_drops)
	box.add_child(_custom)
	# The seed: the same seed makes the same land, for sharing a world's shape.
	_seed.placeholder_text = "World seed (blank: random)"
	_seed.custom_minimum_size.x = 220
	var roll := Button.new()
	roll.text = "Random"
	roll.pressed.connect(func() -> void:
		_audio.ui("ui_tick")
		_seed.text = str(Hardship.random_seed()))
	var seed_row := _option_row("Seed", _seed)
	seed_row.add_child(roll)
	box.add_child(seed_row)
	return scroll


func _option_row(label: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 150
	l.add_theme_font_size_override(&"font_size", 14)
	row.add_child(l)
	row.add_child(control)
	return row


## A preset picked: its death mode and tuning. Custom starts from the numbers showing and opens its box.
func _pick_preset(preset: String) -> void:
	_custom.visible = preset == "custom"
	if preset == "custom":
		_mode = Hardship.ORDER[_custom_mode.selected]
		_tuning = {"drops": _custom_drops.button_pressed}
		for key: String in _sliders:
			_tuning[key] = float((_sliders[key] as HSlider).value)
		return
	_mode = Hardship.PRESETS[preset].mode
	_tuning = (Hardship.PRESETS[preset].tuning as Dictionary).duplicate()


## The seed typed (see Hardship.seed_from), or a rolled one when blank.
func _seed_value() -> int:
	var typed := _seed.text.strip_edges()
	return Hardship.random_seed() if typed == "" else Hardship.seed_from(typed)


func _start() -> void:
	get_tree().change_scene_to_file(MAIN)
