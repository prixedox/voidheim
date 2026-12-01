## Rebinding the keys: every action with its keyboard and mouse bindings; press its button, then the new
## key or mouse button, and it replaces them (pad bindings stay). Saved to user://keys.cfg and read back by
## Controls at start; "Reset" goes back to the game's own.
class_name KeybindPanel
extends VBoxContainer

const PATH := "user://keys.cfg"

## The action waiting for a key, or "".
var waiting := ""
var _buttons := {}


func _ready() -> void:
	add_theme_constant_override("separation", 2)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(420, 260)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	scroll.add_child(grid)
	for action: String in Controls.ACTIONS:
		if not Controls.ACTIONS[action].has("key") and not Controls.ACTIONS[action].has("mouse"):
			continue
		var l := Label.new()
		l.text = Controls.ACTIONS[action].name
		l.custom_minimum_size.x = 200
		grid.add_child(l)
		var b := Button.new()
		b.custom_minimum_size.x = 180
		b.pressed.connect(_wait_for.bind(action))
		grid.add_child(b)
		_buttons[action] = b
	var reset := Button.new()
	reset.text = "Reset keys"
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset.pressed.connect(func() -> void:
		InputBindings.register(Controls.events())
		if FileAccess.file_exists(PATH) and not Capture.active():
			DirAccess.remove_absolute(PATH)
		_refresh())
	add_child(reset)
	_refresh()


func _wait_for(action: String) -> void:
	waiting = action
	_refresh()
	(_buttons[action] as Button).text = "Press a key…"


func _input(event: InputEvent) -> void:
	if waiting == "" or not is_visible_in_tree():
		return
	var pressed := (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo) \
		or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		waiting = ""
		_refresh()
		return
	var text := Controls.bind_text(event)
	if text != "":
		Controls.rebind(waiting, [text])
		_save()
	waiting = ""
	_refresh()


func _refresh() -> void:
	for action: String in _buttons:
		var desk := PackedStringArray()
		for e in InputMap.action_get_events(action):
			if e is InputEventKey or e is InputEventMouseButton:
				desk.append(Controls.event_text(e))
		(_buttons[action] as Button).text = ", ".join(desk) if not desk.is_empty() else "—"


func _save() -> void:
	if Capture.active():
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_error("Could not save keys to %s: %s" % [PATH, error_string(FileAccess.get_open_error())])
		return
	f.store_string(VoidSettings.format_binds(Controls.desk_binds()))
