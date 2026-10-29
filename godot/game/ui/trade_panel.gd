## Trading at the Ring Station: sell what you carry (left), buy what the station stocks (right).
class_name TradePanel
extends CanvasLayer

signal sell_requested(item: String, n: int)
signal buy_requested(item: String, n: int)
signal closed

var _mine := VBoxContainer.new()
var _theirs := VBoxContainer.new()
var _credits := Label.new()


func _ready() -> void:
	visible = false
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -470
	panel.offset_right = 470
	panel.offset_top = -280
	panel.offset_bottom = 280
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.05, 0.09, 0.95)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	var head := HBoxContainer.new()
	var title := Label.new()
	title.text = "RING STATION MARKET"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.95, 0.75, 0.35))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_credits)
	var leave := Button.new()
	leave.text = "Undock"
	leave.pressed.connect(func() -> void: closed.emit())
	head.add_child(leave)
	col.add_child(head)
	var lists := HBoxContainer.new()
	lists.add_theme_constant_override("separation", 24)
	col.add_child(lists)
	for pair: Array in [["You sell", _mine], ["Station sells", _theirs]]:
		var box := VBoxContainer.new()
		box.custom_minimum_size = Vector2(430, 460)
		var l := Label.new()
		l.text = pair[0]
		box.add_child(l)
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		(pair[1] as VBoxContainer).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(pair[1])
		box.add_child(scroll)
		lists.add_child(box)


func open(inv: Dictionary) -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refresh(inv)


func refresh(inv: Dictionary) -> void:
	_credits.text = "%d credits   " % Inventory.count(inv, "credits")
	for c in _mine.get_children():
		c.queue_free()
	for c in _theirs.get_children():
		c.queue_free()
	for id: String in inv:
		if not Trade.PRICES.has(id):
			continue
		_mine.add_child(_row("%d × %s  (%d each)" % [inv[id], Items.display_name(id), Trade.PRICES[id]], [["Sell 1", func() -> void: sell_requested.emit(id, 1)], ["Sell all", func() -> void: sell_requested.emit(id, int(inv[id]))]]))
	for id: String in Trade.STOCK:
		var price: int = Trade.PRICES[id] * Trade.MARKUP
		_theirs.add_child(_row("%s  (%d each)" % [Items.display_name(id), price], [["Buy 1", func() -> void: buy_requested.emit(id, 1)], ["Buy 10", func() -> void: buy_requested.emit(id, 10)]]))


func _row(text: String, buttons: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	for b: Array in buttons:
		var btn := Button.new()
		btn.text = b[0]
		btn.pressed.connect(b[1])
		row.add_child(btn)
	return row
