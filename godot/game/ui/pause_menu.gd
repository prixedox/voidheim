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
## Its entries, in order (Resume first).
var items: Array[MenuItem] = []


func _ready() -> void:
	visible = false
	layer = 10
	# The world goes on behind, blurred and darkened, so the menu reads and the game is still there.
	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var blur := ShaderMaterial.new()
	blur.shader = Shader.new()
	blur.shader.code = """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, 3.0).rgb;
	float left = smoothstep(0.65, 0.0, UV.x);
	COLOR = vec4(c * mix(0.45, 0.18, left), 1.0);
}"""
	veil.material = blur
	add_child(veil)
	var col := VBoxContainer.new()
	col.anchor_top = 0.16
	col.anchor_bottom = 0.95
	col.offset_left = 72
	col.offset_right = 72 + 460
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	var title := Label.new()
	title.text = "PAUSED"
	title.add_theme_font_override(&"font", SuitTheme.face(800, 10))
	title.add_theme_font_size_override(&"font_size", 46)
	col.add_child(title)
	var rule := ColorRect.new()
	rule.color = SuitTheme.TRIM
	rule.custom_minimum_size = Vector2(200, 3)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(rule)
	hardship.add_theme_color_override("font_color", SuitTheme.DIM)
	hardship.add_theme_font_size_override("font_size", 14)
	hardship.custom_minimum_size.x = 440
	col.add_child(hardship)
	var gap := Control.new()
	gap.custom_minimum_size.y = 20
	col.add_child(gap)
	for spec: Array in [["Resume", resume], ["Save and quit to title", to_title], ["Save and quit the game", quit_game]]:
		var sig: Signal = spec[1]
		var item := MenuItem.new(spec[0], func() -> void: sig.emit())
		items.append(item)
		col.add_child(item)
	var gap2 := Control.new()
	gap2.custom_minimum_size.y = 20
	col.add_child(gap2)
	settings.custom_minimum_size.x = 420
	col.add_child(settings)


## Show the world's Hardship mode (an id from Hardship.MODES).
func show_hardship(mode: String) -> void:
	hardship.text = "%s — %s" % [Hardship.MODES[mode].name, Hardship.MODES[mode].about]
	hardship.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func toggle() -> void:
	visible = not visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
	if visible:
		items[0].grab_focus()
