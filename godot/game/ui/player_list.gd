## The player list in co-op (O, v12 T5): everyone in the game with their name in their suit colour, the
## host marked, each guest's round trip, and for the host a Kick button by each guest. Filled from
## Net.roster and refreshed whenever it changes. Opened from Main with `toggle()`.
class_name PlayerList
extends CanvasLayer

var _rows := VBoxContainer.new()
var _title := Label.new()


func _ready() -> void:
	layer = 20
	visible = false
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.3
	panel.anchor_bottom = 0.3
	panel.offset_left = -260
	panel.offset_right = 260
	panel.add_theme_stylebox_override("panel", SuitTheme.panel(SuitTheme.INK_SOLID))
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	_title.add_theme_font_override("font", SuitTheme.face(700, 4))
	_title.add_theme_color_override("font_color", SuitTheme.TRIM)
	col.add_child(_title)
	col.add_child(_rows)
	var hint := Label.new()
	hint.text = "O to close"
	hint.add_theme_color_override("font_color", Color(0.65, 0.63, 0.6))
	col.add_child(hint)
	Net.roster_changed.connect(_refresh)


## Open or close.
func toggle() -> void:
	visible = not visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
	if visible:
		_refresh()


func _refresh() -> void:
	if not visible:
		return
	for c in _rows.get_children():
		c.queue_free()
	var host := Net.role == Net.Role.HOST
	_title.text = "PLAYERS  %d / %d" % [Net.roster.size(), Net.max_players] if host else "PLAYERS  %d" % Net.roster.size()
	if Net.role == Net.Role.OFFLINE:
		_title.text = "PLAYERS"
		var alone := Label.new()
		alone.text = "Playing alone. Host or join from the title's Play Together."
		_rows.add_child(alone)
		return
	var me := multiplayer.get_unique_id()
	var ids := Net.roster.keys()
	ids.sort()
	for id: int in ids:
		var r: Dictionary = Net.roster[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var swatch := ColorRect.new()
		swatch.color = Lobby.color_of(r.color)
		swatch.custom_minimum_size = Vector2(14, 14)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(swatch)
		var name_label := Label.new()
		name_label.text = str(r.name) + ("  (host)" if r.host else "") + ("  (you)" if id == me else "")
		name_label.add_theme_color_override("font_color", Lobby.color_of(r.color))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var ping := Label.new()
		var ms := -1 if r.host else int(r.ping)
		ping.text = "" if r.host else Lobby.ping_text(ms)
		ping.add_theme_color_override("font_color", Lobby.ping_color(ms))
		ping.custom_minimum_size.x = 70
		row.add_child(ping)
		if host and not r.host:
			var kick := Button.new()
			kick.text = "Kick"
			kick.pressed.connect(func() -> void: Net.kick(id))
			row.add_child(kick)
		_rows.add_child(row)
