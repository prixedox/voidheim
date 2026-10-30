## The Holders' logs you've found (L), in order, each one's world, title and words.
class_name LogPanel
extends CanvasLayer

var _text := RichTextLabel.new()


func _ready() -> void:
	visible = false
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -420
	panel.offset_right = 420
	panel.offset_top = -280
	panel.offset_bottom = 280
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.05, 0.07, 0.95)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	_text.bbcode_enabled = true
	_text.custom_minimum_size = Vector2(800, 520)
	panel.add_child(_text)


func toggle(found: PackedStringArray, ending: String) -> void:
	visible = not visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
	_text.text = _logs(found) + ending


## The end of the game: the epilogue and what it took, shown at once; L shows it again later.
func show_ending(found: PackedStringArray, ending: String) -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_text.text = ending + "\n" + _logs(found)


static func _logs(found: PackedStringArray) -> String:
	var parts: PackedStringArray = ["[color=#f2be59][b]THE SIGNAL[/b][/color] — logs of the Holders (%d of %d found)\n" % [found.size(), HolderLogs.LOGS.size()]]
	for id: String in HolderLogs.LOGS:
		if not found.has(id):
			continue
		var l: Array = HolderLogs.LOGS[id]
		parts.append("[b]%s — %s[/b]\n%s\n" % [SolarSystem.BODIES[l[0]].name, l[1], l[2]])
	if found.is_empty():
		parts.append("Nothing yet. The Holders' wrecks lie across every world; their beacons still glow.")
	return "\n".join(parts)
