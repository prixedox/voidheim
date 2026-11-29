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
	panel.add_theme_stylebox_override("panel", SuitTheme.panel(SuitTheme.INK_SOLID))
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
	var total := HolderLogs.LOGS.size() + HolderLogs.NOTES.size() + HolderLogs.RECORDS.size()
	var parts: PackedStringArray = ["[color=#f2be59][b]THE SIGNAL[/b][/color] — what the Holders left, world by world (%d of %d found)" % [found.size(), total]]
	parts.append("[color=#a8a39a]Logs lie in their wrecks, field notes at probes and beacons, vault records on the terminals under the landmarks.[/color]\n")
	for body: String in SolarSystem.BODIES:
		var ids: Array[String] = []
		for source: Dictionary in [HolderLogs.LOGS, HolderLogs.NOTES, HolderLogs.RECORDS]:
			for id: String in source:
				if source[id][0] == body:
					ids.append(id)
		if ids.is_empty():
			continue
		var have := ids.filter(func(id: String) -> bool: return found.has(id))
		parts.append("[color=#f2be59][b]%s[/b][/color] (%d of %d)" % [SolarSystem.BODIES[body].name.to_upper(), have.size(), ids.size()])
		for id: String in have:
			var entry: Array = HolderLogs.LOGS.get(id, HolderLogs.NOTES.get(id, HolderLogs.RECORDS.get(id)))
			var tag := "log" if HolderLogs.LOGS.has(id) else "field note" if HolderLogs.NOTES.has(id) else "vault record"
			parts.append("[b]%s[/b] [color=#a8a39a](%s)[/color]\n%s\n" % [entry[1], tag, entry[2]])
		if have.is_empty():
			parts.append("Nothing found here yet.\n")
	return "\n".join(parts)
