## The title screen: continue, start a new world, host or join a game, settings, quit. Screenshot and
## check runs, and --host / --join on the command line, go straight into the game.
extends Control

const MAIN := "res://game/main.tscn"
const SAVE_PATH := "user://outhold.save"

var _join_address := LineEdit.new()
var _status := Label.new()


func _ready() -> void:
	var direct := Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a == "--host" or a.begins_with("--join="))
	var showing_menu := Array(OS.get_cmdline_user_args()).has("--capture=menu")
	if (Capture.active() and not showing_menu) or direct:
		get_tree().change_scene_to_file.call_deferred(MAIN)
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(SettingsPanel.load_settings().volume))))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://game/ui/menu_bg.gdshader")
	bg.material = sky
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := VBoxContainer.new()
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.anchor_top = 0.18
	col.offset_left = -220
	col.offset_right = 220
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	var title := Label.new()
	title.text = "OUTHOLD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(0.95, 0.75, 0.35))
	title.add_theme_color_override("font_outline_color", Color(0.5, 0.22, 0.08, 0.6))
	title.add_theme_constant_override("outline_size", 14)
	col.add_child(title)
	var sub := Label.new()
	sub.text = "Survive. Build. Terraform. Fly."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.75, 0.72, 0.7))
	col.add_child(sub)
	col.add_child(Control.new())
	var has_save := FileAccess.file_exists(SAVE_PATH)
	if has_save:
		col.add_child(_button("Continue", func() -> void: _start()))
	# How harsh a new world is: picked here, kept with the world.
	var harsh := OptionButton.new()
	for mode: String in Hardship.ORDER:
		harsh.add_item("%s — new world" % Hardship.MODES[mode].name)
	harsh.select(Hardship.ORDER.find(Hardship.DEFAULT))
	var about := Label.new()
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.add_theme_color_override("font_color", Color(0.7, 0.7, 0.72))
	about.add_theme_font_size_override("font_size", 14)
	about.text = Hardship.MODES[Hardship.DEFAULT].about
	harsh.item_selected.connect(func(i: int) -> void:
		Main.new_world_difficulty = Hardship.ORDER[i]
		about.text = Hardship.MODES[Hardship.ORDER[i]].about)
	col.add_child(harsh)
	col.add_child(about)
	col.add_child(_button("New World", _new_world))
	col.add_child(_button("Host a Game (port %d)" % Net.PORT, func() -> void:
		if Net.host() == OK:
			_start()
		else:
			_status.text = "Could not host on port %d." % Net.PORT))
	_join_address.placeholder_text = "Host address, e.g. 192.168.1.20"
	col.add_child(_join_address)
	col.add_child(_button("Join", func() -> void:
		var address := _join_address.text.strip_edges()
		if address == "":
			_status.text = "Type the host's address first."
		elif Net.join(address) == OK:
			_status.text = "Joining %s…" % address
			_start()
		else:
			_status.text = "Could not reach %s." % address))
	var settings := SettingsPanel.new()
	col.add_child(settings)
	col.add_child(_button("Quit", func() -> void: get_tree().quit()))
	col.add_child(_status)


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


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 40
	b.pressed.connect(on_press)
	return b
