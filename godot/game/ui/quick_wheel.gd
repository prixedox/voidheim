## The pad's quick wheel: hold Back and a ring of the keyboard-only controls opens (Controls.WHEEL); tilt a
## stick at one and let go of Back to use it. Drawn, no scene.
class_name QuickWheel
extends CanvasLayer

const RADIUS := 150.0
const SLOT_RADIUS := 46.0
## How far a stick must tilt to pick a slot; less leaves the wheel on none.
const PICK_TILT := 0.45

var _labels := PackedStringArray()
var _picked := -1
var _canvas := Control.new()


func _ready() -> void:
	layer = 60
	visible = false
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_wheel)
	add_child(_canvas)


func open(labels: PackedStringArray) -> void:
	_labels = labels
	_picked = -1
	visible = true
	_canvas.queue_redraw()


## Shut the wheel; the slot picked, or -1.
func close() -> int:
	visible = false
	return _picked


## Point the wheel with a stick's tilt (y down, as the pad gives it).
func aim(stick: Vector2) -> void:
	var was := _picked
	_picked = slot_at(stick, _labels.size())
	if _picked != was:
		_canvas.queue_redraw()


## The slot a tilt points at, clockwise from the top, or -1 below PICK_TILT.
static func slot_at(stick: Vector2, slots: int) -> int:
	if slots <= 0 or stick.length() < PICK_TILT:
		return -1
	var turn := fposmod(atan2(stick.x, -stick.y), TAU)
	return int(round(turn / (TAU / slots))) % slots


func _draw_wheel() -> void:
	var centre := _canvas.size / 2.0
	_canvas.draw_circle(centre, RADIUS + SLOT_RADIUS + 10.0, Color(0.05, 0.06, 0.08, 0.72))
	var font := ThemeDB.fallback_font
	for i in _labels.size():
		var turn := TAU * i / _labels.size()
		var at := centre + Vector2(sin(turn), -cos(turn)) * RADIUS
		var lit := i == _picked
		_canvas.draw_circle(at, SLOT_RADIUS, Color(0.95, 0.55, 0.2, 0.9) if lit else Color(0.2, 0.22, 0.27, 0.9))
		var text := _labels[i]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 15).x
		_canvas.draw_string(font, at + Vector2(-w / 2.0, 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.BLACK if lit else Color(0.9, 0.92, 0.95))
	var hint := "Tilt a stick, let go of Back"
	var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, -1, 14).x
	_canvas.draw_string(font, centre + Vector2(-hw / 2.0, 5.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.75, 0.78, 0.85))
