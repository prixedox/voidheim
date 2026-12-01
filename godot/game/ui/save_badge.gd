## A small "SAVED" mark low in the right corner with a turning ring, shown for a moment after every save
## so autosaves are seen and a save by hand is confirmed.
class_name SaveBadge
extends CanvasLayer

const SHOW_S := 2.2

var _box := HBoxContainer.new()
var _ring := Label.new()
var _left := 0.0


func _ready() -> void:
	layer = 9
	_box.anchor_left = 1.0
	_box.anchor_right = 1.0
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_left = -170
	_box.offset_right = -28
	_box.offset_top = -132
	_box.offset_bottom = -104
	_box.alignment = BoxContainer.ALIGNMENT_END
	_box.add_theme_constant_override("separation", 8)
	_ring.text = "◐"
	_ring.add_theme_font_size_override(&"font_size", 18)
	_ring.add_theme_color_override(&"font_color", SuitTheme.TRIM)
	_box.add_child(_ring)
	var l := Label.new()
	l.text = "SAVED"
	l.add_theme_font_override(&"font", SuitTheme.face(700, 4))
	l.add_theme_font_size_override(&"font_size", 14)
	l.add_theme_color_override(&"font_color", SuitTheme.TEXT)
	_box.add_child(l)
	_box.modulate.a = 0.0
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)


func flash() -> void:
	_left = SHOW_S


func _process(delta: float) -> void:
	if _left <= 0.0:
		_box.modulate.a = move_toward(_box.modulate.a, 0.0, delta * 3.0)
		return
	_left -= delta
	_box.modulate.a = move_toward(_box.modulate.a, 1.0, delta * 6.0)
	_ring.text = ["◐", "◓", "◑", "◒"][int(_left * 8.0) % 4]
