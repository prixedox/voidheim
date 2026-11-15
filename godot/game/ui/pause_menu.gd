## Esc in game: resume, settings, save and go to the title, or quit. The world keeps going behind it
## (others may be playing in it).
class_name PauseMenu
extends CanvasLayer

signal resume
signal to_title
signal quit_game

var settings := SettingsPanel.new()
## The world's Hardship, shown at the top.
var hardship := Label.new()


func _ready() -> void:
	visible = false
	layer = 10
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -220
	panel.offset_right = 220
	panel.offset_top = -170
	panel.offset_bottom = 170
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.08, 0.94)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	hardship.add_theme_color_override("font_color", Color(0.95, 0.75, 0.35))
	col.add_child(hardship)
	for spec: Array in [["Resume", resume], ["Save and quit to title", to_title], ["Save and quit the game", quit_game]]:
		var b := Button.new()
		b.text = spec[0]
		var sig: Signal = spec[1]
		b.pressed.connect(func() -> void: sig.emit())
		col.add_child(b)
	col.add_child(settings)


## Show the world's Hardship mode (an id from Hardship.MODES).
func show_hardship(mode: String) -> void:
	hardship.text = "%s — %s" % [Hardship.MODES[mode].name, Hardship.MODES[mode].about]
	hardship.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func toggle() -> void:
	visible = not visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
