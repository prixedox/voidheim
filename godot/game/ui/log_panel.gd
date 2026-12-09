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


func toggle(found: PackedStringArray, ending: String, sides: PackedStringArray = PackedStringArray()) -> void:
	visible = not visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
	_text.text = _sides(sides) + _logs(found) + ending


## v12: the side goals, three to a world, those done ticked.
static func _sides(done: PackedStringArray) -> String:
	var parts: PackedStringArray = ["[color=#f2be59][b]SIDE GOALS[/b][/color] (%d of %d done)" % [done.size(), Goals.SIDE.size()]]
	for id: String in Goals.SIDE:
		var g: Dictionary = Goals.SIDE[id]
		var mark := "[color=#7fd8c0]done[/color]" if done.has(id) else "[color=#a8a39a]%s[/color]" % SolarSystem.BODIES[g.world].name
		parts.append("[b]%s[/b] (%s): %s" % [g.title, mark, g.how])
	return "\n".join(parts) + "\n\n"


## The end of the game: the epilogue and what it took, shown at once; L shows it again later.
func show_ending(found: PackedStringArray, ending: String) -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_text.text = ending + "\n" + _logs(found)


static func _logs(found: PackedStringArray) -> String:
	var total := HolderLogs.LOGS.size() + HolderLogs.NOTES.size() + HolderLogs.RECORDS.size()
	var parts := PackedStringArray()
	# v12: the pilot's own diary first, newest last.
	var diary := Array(found).filter(func(id: String) -> bool: return Story.is_diary(id))
	if not diary.is_empty():
		parts.append("[color=#7fd8c0][b]YOUR DIARY[/b][/color] (%d of %d)" % [diary.size(), Story.DIARY.size()])
		for id: String in diary:
			parts.append("%s[b]%s[/b]\n%s\n" % [_still(id), Story.DIARY[id][1], Story.DIARY[id][2]])
	# v13 X2: the planet's changes, a card per stage reached, in order.
	var cards := Array(found).filter(func(id: String) -> bool: return StageMoments.is_card(id))
	if not cards.is_empty():
		parts.append("[color=#7fd8c0][b]THE PLANET CHANGING[/b][/color]")
		for id: String in cards:
			var c := StageMoments.card(id)
			parts.append("%s[b]%s[/b]\n%s\n" % [_still(id), c[0], c[1]])
	parts.append("[color=#f2be59][b]THE SIGNAL[/b][/color] — what the Holders left, world by world (%d of %d found)" % [Story.holder_count(found), total])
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
			parts.append("%s[b]%s[/b] [color=#a8a39a](%s)[/color]\n%s\n" % [_still(id), entry[1], tag, entry[2]])
		if have.is_empty():
			parts.append("Nothing found here yet.\n")
	return "\n".join(parts)


## v13 Y3: a card's still above its text, half size ("" where there is none).
static func _still(id: String) -> String:
	var path := StageMoments.still(id)
	if path == "" or not ResourceLoader.exists(path):
		return ""
	return "[img=%dx%d]%s[/img]\n" % [StageMoments.STILL_SIZE.x / 2, StageMoments.STILL_SIZE.y / 2, path]
