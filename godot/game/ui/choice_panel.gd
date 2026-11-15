## E on a factory machine: pick from lists of choices — what a crafter makes, where a landing pad sends
## and what it loads. Each choice carries a value ("recipe:plate", "dest:rime") handed back when picked.
class_name ChoicePanel
extends CanvasLayer

signal picked(value: String)

var _title := Label.new()
var _list := VBoxContainer.new()


func _ready() -> void:
	visible = false
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -260
	panel.offset_right = 260
	panel.offset_top = -180
	panel.offset_bottom = 180
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.05, 0.09, 0.95)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var head := HBoxContainer.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_color_override("font_color", Color(0.95, 0.75, 0.35))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var shut := Button.new()
	shut.text = "Close"
	shut.pressed.connect(close)
	head.add_child(shut)
	col.add_child(head)
	var scroll := ScrollContainer.new()
	# Long choices wrap instead of pushing their buttons out of sight.
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	col.add_child(scroll)


## Show `sections`: [[heading, [[label, value, chosen], …]], …]; the chosen ones are marked and can't be
## picked again.
func open(title: String, sections: Array) -> void:
	_title.text = title.to_upper()
	for c in _list.get_children():
		c.queue_free()
	var first: Button = null
	for section: Array in sections:
		if sections.size() > 1:
			var h := Label.new()
			h.text = section[0]
			h.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
			_list.add_child(h)
		for choice: Array in section[1]:
			var row := HBoxContainer.new()
			var l := Label.new()
			l.text = choice[0]
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			var b := Button.new()
			b.text = "Chosen" if choice[2] else "Choose"
			b.disabled = choice[2]
			var value: String = choice[1]
			b.pressed.connect(func() -> void:
				picked.emit(value)
				close())
			row.add_child(b)
			_list.add_child(row)
			if first == null and not b.disabled:
				first = b
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# A gamepad needs somewhere to start.
	if first != null:
		first.grab_focus()


func close() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
