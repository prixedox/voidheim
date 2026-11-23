## A title-menu entry: plain capitals on the glass until the pointer or focus comes to it, then an orange
## trim bar slides in at its left, the text steps aside and brightens, and the suit ticks.
class_name MenuItem
extends Button

## How far the text steps right under the pointer (px).
const STEP := 14.0
const SLIDE_S := 0.12

signal ticked

var _bar := ColorRect.new()
## One padding box for every state, so the step aside shows whichever state the button is in.
var _pad := StyleBoxEmpty.new()
var _tween: Tween


func _init(label: String, on_press: Callable) -> void:
	text = label.to_upper()
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	flat = true
	custom_minimum_size = Vector2(320, 44)
	focus_mode = Control.FOCUS_ALL
	pressed.connect(on_press)


func _ready() -> void:
	add_theme_font_override(&"font", SuitTheme.face(600, 2))
	add_theme_font_size_override(&"font_size", 22)
	add_theme_color_override(&"font_color", SuitTheme.DIM)
	_pad.content_margin_left = 18
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"hover_pressed"]:
		add_theme_stylebox_override(state, _pad)
	_bar.color = SuitTheme.TRIM
	_bar.size = Vector2(0, 26)
	_bar.position = Vector2(0, 9)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	mouse_entered.connect(grab_focus)
	focus_entered.connect(_lit.bind(true))
	focus_exited.connect(_lit.bind(false))


## Whether its trim bar is out (it has the pointer or focus).
func lit() -> bool:
	return _bar.size.x > 0.5


func _lit(on: bool) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_bar, "size:x", 4.0 if on else 0.0, SLIDE_S)
	_tween.tween_property(_pad, "content_margin_left", 18.0 + STEP if on else 18.0, SLIDE_S)
	add_theme_color_override(&"font_color", Color.WHITE if on else SuitTheme.DIM)
	add_theme_color_override(&"font_focus_color", Color.WHITE)
	add_theme_color_override(&"font_hover_color", Color.WHITE)
	if on:
		ticked.emit()
