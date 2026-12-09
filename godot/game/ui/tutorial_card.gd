## The tutorial's card and marker (v12 T1, see Tutorial): a pane at the bottom right with the step you're on,
## its key and how far along the flow you are, and a key badge floating over the thing the step points at
## (a deposit, the fabricator, the pod), with an arrow down to it. Main feeds it each frame; it reads nothing.
class_name TutorialCard
extends Control

## The key that skips the whole flow, shown on the card.
const SKIP_KEY := KEY_F4

var _pane := PanelContainer.new()
var _title := Label.new()
var _step := Label.new()
var _text := Label.new()
var _skip := Label.new()
var _badge := PanelContainer.new()
var _badge_key := Label.new()
var _arrow := Label.new()
var _shown := -1
var _fade := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pane.add_theme_stylebox_override(&"panel", SuitTheme.panel(Color(SuitTheme.INK, 0.78), 3))
	_pane.anchor_left = 1.0
	_pane.anchor_right = 1.0
	_pane.anchor_top = 1.0
	_pane.anchor_bottom = 1.0
	_pane.offset_left = -440
	_pane.offset_right = -20
	_pane.offset_top = -20
	_pane.offset_bottom = -20
	_pane.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pane)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_pane.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	_title.add_theme_font_override(&"font", SuitTheme.face(700, 2))
	_title.add_theme_color_override("font_color", SuitTheme.TRIM)
	_title.add_theme_font_size_override("font_size", 18)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_step.add_theme_color_override("font_color", SuitTheme.DIM)
	_step.add_theme_font_size_override("font_size", 14)
	head.add_child(_step)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 396
	_text.add_theme_color_override("font_color", SuitTheme.TEXT)
	_text.add_theme_font_size_override("font_size", 16)
	box.add_child(_text)
	_skip.text = "%s skips the tutorial · Settings turns it off" % OS.get_keycode_string(SKIP_KEY)
	_skip.add_theme_color_override("font_color", SuitTheme.DIM)
	_skip.add_theme_font_size_override("font_size", 12)
	box.add_child(_skip)
	# The badge over the thing to press: the key in a trimmed box, an arrow under it.
	_badge.add_theme_stylebox_override(&"panel", SuitTheme.panel(Color(SuitTheme.INK, 0.85), 2))
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.visible = false
	add_child(_badge)
	_badge_key.add_theme_font_override(&"font", SuitTheme.face(700, 1))
	_badge_key.add_theme_color_override("font_color", SuitTheme.TRIM)
	_badge_key.add_theme_font_size_override("font_size", 16)
	_badge.add_child(_badge_key)
	_arrow.text = "▼"
	_arrow.add_theme_color_override("font_color", SuitTheme.TRIM)
	_arrow.add_theme_color_override("font_outline_color", Color.BLACK)
	_arrow.add_theme_constant_override("outline_size", 4)
	_arrow.add_theme_font_size_override("font_size", 20)
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.visible = false
	add_child(_arrow)
	visible = false


## Show step `i` (Tutorial.STEPS; -1 hides the card) with `key` the name of its bound key, and the marker
## at `mark` on screen when `marked` (the thing is in front of the camera and near).
func show_step(i: int, key: String, marked: bool, mark: Vector2) -> void:
	visible = i >= 0
	if i < 0:
		_shown = -1
		return
	if i != _shown:
		_shown = i
		_fade = 0.0
		_title.text = Tutorial.STEPS[i].title
		_step.text = Tutorial.progress(i)
		_text.text = Tutorial.card(i, key)
	_badge_key.text = key if key != "" else "HERE"
	_badge.visible = marked
	_arrow.visible = marked
	if marked:
		_badge.reset_size()
		_badge.position = mark - Vector2(_badge.size.x * 0.5, _badge.size.y + 26.0)
		_arrow.reset_size()
		# The arrow bobs, so the eye finds it.
		_arrow.position = mark - Vector2(_arrow.size.x * 0.5, 26.0 - sin(Time.get_ticks_msec() * 0.006) * 4.0)


func _process(delta: float) -> void:
	if not visible:
		return
	# A new card slides in from the right.
	_fade = minf(_fade + delta * 3.0, 1.0)
	_pane.modulate.a = _fade
	_pane.offset_left = -440 + (1.0 - _fade) * 60.0
	_pane.offset_right = -20 + (1.0 - _fade) * 60.0
