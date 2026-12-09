## Graphics, the window, the mouse, the view and the volume, saved to the settings file as they change;
## and the keys, rebound on a page of their own (KeybindPanel).
class_name SettingsPanel
extends VBoxContainer

const PATH := "user://settings.cfg"

signal changed(settings: Dictionary)

var settings := VoidSettings.DEFAULTS.duplicate()
var keybinds := KeybindPanel.new()


static func load_settings() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return VoidSettings.DEFAULTS.duplicate()
	var r := VoidSettings.parse(FileAccess.get_file_as_string(PATH))
	for e: String in r.errors:
		push_warning("settings: " + e)
	return r.settings


## The window as the settings ask: fullscreen, or a window of the chosen size, centred. Screenshot,
## check and headless runs keep the window they were started with.
static func apply_display(s: Dictionary) -> void:
	if _capturing() or DisplayServer.get_name() == "headless":
		return
	apply_ui_scale(s)
	if bool(s.fullscreen):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var want := VoidSettings.size_of(s.resolution)
	var screen := DisplayServer.screen_get_usable_rect()
	want = want.min(screen.size)
	DisplayServer.window_set_size(want)
	DisplayServer.window_set_position(screen.position + (screen.size - want) / 2)


## v12 T3: the UI scale as the window's content scale (2D only; the 3D view keeps its resolution).
## Screenshot runs keep 1.
static func apply_ui_scale(s: Dictionary) -> void:
	if _capturing():
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.root.content_scale_factor = float(s.get("ui_scale", 1.0))


## v14 Z2: the panel in a box that scrolls it, filling the height its page leaves: the settings are taller
## than the screen at 720 p, and ran off its foot (in the pause menu) or pushed Back into the key hints (on
## the title). A focused row scrolls into view, for the pad.
static func scrolled(panel: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "SettingsScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size.x = panel.custom_minimum_size.x + 16.0
	scroll.add_child(panel)
	# Shown, it opens at the top: the first row takes the focus before the layout is done, and following
	# it then scrolled a row too far.
	scroll.visibility_changed.connect(func() -> void:
		if scroll.is_visible_in_tree():
			(func() -> void: scroll.scroll_vertical = 0).call_deferred())
	return scroll


func _ready() -> void:
	settings = load_settings()
	add_theme_constant_override("separation", 8)
	var q := OptionButton.new()
	for name: String in Scenery.NAMES:
		q.add_item(name.capitalize())
	q.selected = Scenery.NAMES.find(settings.quality)
	q.item_selected.connect(func(i: int) -> void: _store("quality", Scenery.NAMES[i]))
	add_child(_row("Graphics", q))
	var full := CheckButton.new()
	full.button_pressed = settings.fullscreen
	full.toggled.connect(func(on: bool) -> void:
		_store("fullscreen", on)
		apply_display(settings))
	add_child(_row("Fullscreen", full))
	var res := OptionButton.new()
	for r: String in VoidSettings.RESOLUTIONS:
		res.add_item(r.replace("x", " × "))
	res.selected = VoidSettings.RESOLUTIONS.find(settings.resolution)
	res.item_selected.connect(func(i: int) -> void:
		_store("resolution", VoidSettings.RESOLUTIONS[i])
		apply_display(settings))
	add_child(_row("Window size", res))
	add_child(_row("Mouse sensitivity", _slider(VoidSettings.SENSITIVITY_RANGE, 0.05, settings.sensitivity, "sensitivity")))
	var inv := CheckButton.new()
	inv.button_pressed = settings.invert_y
	inv.toggled.connect(func(on: bool) -> void: _store("invert_y", on))
	add_child(_row("Invert look", inv))
	add_child(_row("Field of view", _slider(VoidSettings.FOV_RANGE, 1.0, settings.fov, "fov")))
	add_child(_row("Volume", _slider(Vector2(0.0, 1.0), 0.05, settings.volume, "volume")))
	# v12 audio: the music, the world's sounds and the interface, each on its own bus.
	for key: String in VoidSettings.VOLUMES:
		add_child(_row({"music": "Music", "sfx": "Effects", "ui": "Interface"}[key], _slider(Vector2(0.0, 1.0), 0.05, float(settings.get(key, VoidSettings.DEFAULTS[key])), key)))
	# v12 T1: the first hour's tutorial cards (Tutorial) on or off.
	var t := CheckBox.new()
	t.button_pressed = bool(settings.get("tutorial", true))
	t.toggled.connect(func(on: bool) -> void: _store("tutorial", on))
	add_child(_row("Tutorial", t))
	# v12 T3: accessibility.
	var head := Label.new()
	head.text = "Accessibility"
	add_child(head)
	add_child(_row("UI scale", _slider(VoidSettings.UI_SCALE_RANGE, 0.05, float(settings.get("ui_scale", 1.0)), "ui_scale")))
	var pal := OptionButton.new()
	for name: String in Access.PALETTES:
		pal.add_item({"normal": "Standard", "safe": "Colour-blind safe"}.get(name, name.capitalize()))
	pal.selected = Access.PALETTES.keys().find(settings.get("palette", "normal"))
	pal.item_selected.connect(func(i: int) -> void: _store("palette", Access.PALETTES.keys()[i]))
	add_child(_row("HUD colours", pal))
	for spec: Array in [["captions", "Sound captions"], ["toggle_sprint", "Sprint: toggle"], ["toggle_block", "Block: toggle"],
			["camera_shake", "Camera shake"], ["flashes", "Flashes and hit pauses"], ["head_bob", "Head bob"]]:
		var key: String = spec[0]
		var c := CheckButton.new()
		c.button_pressed = bool(settings.get(key, VoidSettings.DEFAULTS[key]))
		c.toggled.connect(func(on: bool) -> void: _store(key, on))
		add_child(_row(spec[1], c))
	# v12 T5: who others see in co-op: a name (kept when it's one the host would keep) and a suit colour.
	var player_name := LineEdit.new()
	player_name.text = str(settings.get("name", VoidSettings.DEFAULTS.name))
	player_name.max_length = Lobby.NAME_MAX
	player_name.custom_minimum_size.x = 220
	player_name.text_changed.connect(func(text: String) -> void:
		if Lobby.valid_name(text):
			_store("name", text))
	player_name.focus_exited.connect(func() -> void:
		var clean := Lobby.clean_name(player_name.text)
		player_name.text = clean if clean != "" else str(settings.get("name", VoidSettings.DEFAULTS.name))
		_store("name", player_name.text))
	add_child(_row("Player name", player_name))
	var color := OptionButton.new()
	for i in Lobby.COLORS.size():
		var swatch := Image.create(14, 14, false, Image.FORMAT_RGBA8)
		swatch.fill(Lobby.COLORS[i][1])
		color.add_icon_item(ImageTexture.create_from_image(swatch), Lobby.COLORS[i][0], i)
	color.select(int(settings.get("color", 0)) if Lobby.valid_color(settings.get("color", 0)) else 0)
	color.item_selected.connect(func(i: int) -> void: _store("color", i))
	add_child(_row("Suit colour", color))
	var keys := Button.new()
	keys.text = "Rebind keys…"
	keys.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	keys.pressed.connect(func() -> void: keybinds.visible = not keybinds.visible)
	add_child(keys)
	keybinds.visible = false
	add_child(keybinds)


func _slider(range_of: Vector2, step: float, value: float, key: String) -> HSlider:
	var s := HSlider.new()
	s.min_value = range_of.x
	s.max_value = range_of.y
	s.step = step
	s.value = value
	s.custom_minimum_size.x = 220
	s.value_changed.connect(func(v: float) -> void:
		_store(key, v)
		if key == "ui_scale":
			apply_ui_scale(settings))
	return s


func _store(key: String, value: Variant) -> void:
	settings[key] = value
	if not _capturing():
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		if f == null:
			push_error("Could not save settings to %s: %s" % [PATH, error_string(FileAccess.get_open_error())])
		else:
			f.store_string(VoidSettings.format(settings))
	changed.emit(settings)


func _row(label: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 170
	row.add_child(l)
	row.add_child(control)
	return row


## Whether a capture run is on (the Capture autoload), looked up at run time so this script also loads
## where autoloads don't (unit tests).
static func _capturing() -> bool:
	var root := (Engine.get_main_loop() as SceneTree).root if Engine.get_main_loop() is SceneTree else null
	var c := root.get_node_or_null("Capture") if root else null
	return c != null and bool(c.call("active"))
