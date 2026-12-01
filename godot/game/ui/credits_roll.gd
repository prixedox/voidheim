## The credits (Credits.ROLL) rolling up the middle of the screen over a dark wash; any key or click
## hurries it to the end. Emits `finished` once the last line has gone by (or at once when skipped twice).
class_name CreditsRoll
extends Control

signal finished

var _text := RichTextLabel.new()
var _t := 0.0
var _speed := 1.0
var _done := false
## Where the roll stands, 0 to 1 (for screenshots).
var progress := 0.0:
	set(v):
		progress = clampf(v, 0.0, 1.0)
		_t = progress * Credits.SECONDS
		_place()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var wash := ColorRect.new()
	wash.color = Color(0.01, 0.012, 0.016, 0.82)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wash)
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.anchor_left = 0.2
	_text.anchor_right = 0.8
	_text.add_theme_font_size_override(&"normal_font_size", 24)
	_text.add_theme_color_override(&"default_color", SuitTheme.TEXT)
	_text.text = Credits.text()
	add_child(_text)
	_place()


func _process(delta: float) -> void:
	if _done:
		return
	_t += delta * _speed
	_place()
	if _t >= Credits.SECONDS:
		_done = true
		finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _done or not visible:
		return
	if (event is InputEventKey and event.is_pressed() and not event.is_echo()) or (event is InputEventMouseButton and event.is_pressed()):
		get_viewport().set_input_as_handled()
		if _speed > 1.0:
			_t = Credits.SECONDS
		_speed = 8.0


## From below the bottom edge to above the top, over CREDITS_SECONDS.
func _place() -> void:
	if not is_inside_tree():
		return
	var h := get_viewport_rect().size.y
	var tall := maxf(_text.get_content_height(), 900.0)
	_text.position.y = lerpf(h, -tall, clampf(_t / Credits.SECONDS, 0.0, 1.0))
