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
	var logs := Array(found).filter(func(id: String) -> bool: return HolderLogs.LOGS.has(id))
	var parts: PackedStringArray = ["[color=#f2be59][b]THE SIGNAL[/b][/color] — logs of the Holders (%d of %d found)\n" % [logs.size(), HolderLogs.LOGS.size()]]
	for id: String in HolderLogs.LOGS:
		if not found.has(id):
			continue
		var l: Array = HolderLogs.LOGS[id]
		parts.append("[b]%s — %s[/b]\n%s\n" % [SolarSystem.BODIES[l[0]].name, l[1], l[2]])
	if not Array(found).any(func(id: String) -> bool: return HolderLogs.LOGS.has(id)):
		parts.append("Nothing yet. The Holders' wrecks lie across every world; their beacons still glow.")
	var notes := Array(found).filter(func(id: String) -> bool: return HolderLogs.NOTES.has(id))
	parts.append("\n[color=#f2be59][b]FIELD NOTES[/b][/color] — from crashed probes and signal beacons (%d of %d found)\n" % [notes.size(), HolderLogs.NOTES.size()])
	for id: String in HolderLogs.NOTES:
		if not found.has(id):
			continue
		var n: Array = HolderLogs.NOTES[id]
		parts.append("[b]%s — %s[/b]\n%s\n" % [SolarSystem.BODIES[n[0]].name, n[1], n[2]])
	if notes.is_empty():
		parts.append("None yet. Search the crashed probes and signal beacons.")
	var records := Array(found).filter(func(id: String) -> bool: return HolderLogs.RECORDS.has(id))
	parts.append("\n[color=#f2be59][b]VAULT RECORDS[/b][/color] — from the terminals in the Holders' vaults (%d of %d found)\n" % [records.size(), HolderLogs.RECORDS.size()])
	for id: String in HolderLogs.RECORDS:
		if found.has(id):
			var r: Array = HolderLogs.RECORDS[id]
			parts.append("[b]%s — %s[/b]\n%s\n" % [SolarSystem.BODIES[r[0]].name, r[1], r[2]])
	if records.is_empty():
		parts.append("None yet. Look for the round hatches by the landmarks: the Holders dug vaults under them.")
	return "\n".join(parts)
