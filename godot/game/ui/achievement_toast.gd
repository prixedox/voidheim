## The toast for a fresh achievement (Achievements): a round badge in the mark's colour with its glyph,
## "ACHIEVEMENT" and its title, sliding in at the top right under the planet panel. Several earned at once
## wait their turn. Main calls `push(id)`.
class_name AchievementToast
extends CanvasLayer

## How long each toast stays (s), and how long its slide takes.
const SHOW_S := 4.0
const SLIDE_S := 0.3
const WIDTH := 340.0

var _queue: Array[String] = []
var _box := PanelContainer.new()
var _badge := Label.new()
var _ring := Panel.new()
var _title := Label.new()
var _left := 0.0


func _ready() -> void:
	layer = 12
	_box.anchor_left = 1.0
	_box.anchor_right = 1.0
	_box.offset_left = -WIDTH - 24.0
	_box.offset_right = -24.0
	_box.offset_top = 150.0
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_stylebox_override("panel", SuitTheme.panel(SuitTheme.INK_SOLID))
	add_child(_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_box.add_child(row)
	_ring.custom_minimum_size = Vector2(44, 44)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_ring)
	_badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge.add_theme_font_size_override(&"font_size", 22)
	_badge.add_theme_color_override(&"font_color", Color(0.08, 0.08, 0.1))
	_ring.add_child(_badge)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	var head := Label.new()
	head.text = "ACHIEVEMENT"
	head.add_theme_font_override(&"font", SuitTheme.face(700, 4))
	head.add_theme_font_size_override(&"font_size", 12)
	head.add_theme_color_override(&"font_color", SuitTheme.TRIM)
	col.add_child(head)
	_title.add_theme_font_size_override(&"font_size", 18)
	_title.add_theme_color_override(&"font_color", SuitTheme.TEXT)
	col.add_child(_title)
	_box.modulate.a = 0.0


## Queue mark `id`'s toast.
func push(id: String) -> void:
	if Achievements.known(id):
		_queue.append(id)


func _show(id: String) -> void:
	var def: Dictionary = Achievements.DEFS[id]
	var color: Color = Achievements.COLORS.get(def.kind, SuitTheme.TRIM)
	var round := StyleBoxFlat.new()
	round.bg_color = color
	round.set_corner_radius_all(22)
	round.border_color = color.lightened(0.4)
	round.set_border_width_all(2)
	_ring.add_theme_stylebox_override("panel", round)
	_badge.text = def.icon
	_title.text = def.title
	_left = SHOW_S
	var t := _box.create_tween()
	t.tween_method(_slide, WIDTH + 40.0, 0.0, SLIDE_S).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## The toast pushed `x` px right of its place (in from the screen's edge).
func _slide(x: float) -> void:
	_box.offset_left = x - WIDTH - 24.0
	_box.offset_right = x - 24.0


func _process(delta: float) -> void:
	if _left <= 0.0:
		_box.modulate.a = move_toward(_box.modulate.a, 0.0, delta * 3.0)
		if _box.modulate.a <= 0.0 and not _queue.is_empty():
			_show(_queue.pop_front())
		return
	_left -= delta
	_box.modulate.a = move_toward(_box.modulate.a, 1.0, delta / SLIDE_S)
