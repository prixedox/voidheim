## Graphics quality and mouse sensitivity, saved to the settings file as they change.
class_name SettingsPanel
extends VBoxContainer

const PATH := "user://settings.cfg"

signal changed(settings: Dictionary)

var settings := VoidSettings.DEFAULTS.duplicate()


static func load_settings() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return VoidSettings.DEFAULTS.duplicate()
	var r := VoidSettings.parse(FileAccess.get_file_as_string(PATH))
	for e: String in r.errors:
		push_warning("settings: " + e)
	return r.settings


func _ready() -> void:
	settings = load_settings()
	add_theme_constant_override("separation", 10)
	var q := OptionButton.new()
	for name: String in Scenery.NAMES:
		q.add_item(name.capitalize())
	q.selected = Scenery.NAMES.find(settings.quality)
	q.item_selected.connect(func(i: int) -> void: _store("quality", Scenery.NAMES[i]))
	add_child(_row("Graphics", q))
	var s := HSlider.new()
	s.min_value = VoidSettings.SENSITIVITY_RANGE.x
	s.max_value = VoidSettings.SENSITIVITY_RANGE.y
	s.step = 0.05
	s.value = settings.sensitivity
	s.custom_minimum_size.x = 220
	s.value_changed.connect(func(v: float) -> void: _store("sensitivity", v))
	add_child(_row("Mouse sensitivity", s))
	var v := HSlider.new()
	v.min_value = 0.0
	v.max_value = 1.0
	v.step = 0.05
	v.value = settings.volume
	v.custom_minimum_size.x = 220
	v.value_changed.connect(func(x: float) -> void: _store("volume", x))
	add_child(_row("Volume", v))
	# v12 audio: the music, the world's sounds and the interface, each on its own bus.
	for key: String in VoidSettings.VOLUMES:
		var b := HSlider.new()
		b.min_value = 0.0
		b.max_value = 1.0
		b.step = 0.05
		b.value = float(settings.get(key, VoidSettings.DEFAULTS[key]))
		b.custom_minimum_size.x = 220
		b.value_changed.connect(func(x: float) -> void: _store(key, x))
		add_child(_row({"music": "Music", "sfx": "Effects", "ui": "Interface"}[key], b))
	# v12 T1: the first hour's tutorial cards (Tutorial) on or off.
	var t := CheckBox.new()
	t.button_pressed = bool(settings.get("tutorial", true))
	t.toggled.connect(func(on: bool) -> void: _store("tutorial", on))
	add_child(_row("Tutorial", t))


func _store(key: String, value: Variant) -> void:
	settings[key] = value
	if not Capture.active():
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
