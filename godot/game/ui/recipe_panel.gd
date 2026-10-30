## E on a factory crafter: pick what it makes from a list of its recipes, each with what goes in.
class_name RecipePanel
extends CanvasLayer

signal picked(recipe: String)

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
	col.add_child(_list)


## Show `kind`'s recipes, `current` marked as running.
func open(kind: String, current: String) -> void:
	_title.text = Build.PIECES[kind].name.to_upper()
	for c in _list.get_children():
		c.queue_free()
	var first: Button = null
	for r: String in Factory.MACHINES[kind].recipes:
		var def: Dictionary = Recipes.DEFS[r]
		var ins := PackedStringArray()
		for id: String in def.in:
			ins.append("%d %s" % [def.in[id], Items.display_name(id)])
		var row := HBoxContainer.new()
		var l := Label.new()
		var out_id: String = def.out.keys()[0]
		l.text = "%d %s  ←  %s" % [def.out[out_id], Items.display_name(out_id), ", ".join(ins)]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b := Button.new()
		b.text = "Making" if r == current else "Make"
		b.disabled = r == current
		b.pressed.connect(func() -> void:
			picked.emit(r)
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
