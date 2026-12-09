## Esc in game: resume, settings, the controls and suit display pages, save and go to the title, or quit. The world keeps going behind it
## (others may be playing in it).
class_name PauseMenu
extends CanvasLayer

signal resume
signal save_now
signal to_title
signal quit_game

var settings := SettingsPanel.new()
## The world's Hardship, shown at the top.
var hardship := Label.new()
## Its entries, in order (Resume first).
var items: Array[MenuItem] = []
## The page open at the right ("controls", "suit" or ""), and what it shows: rows of [name, text, text].
var page := ""
var page_rows: Array[PackedStringArray] = []
var _page_box := VBoxContainer.new()
var _settings_box := VBoxContainer.new()
var _page_title := Label.new()
var _page_grid := GridContainer.new()

## The suit display page: every HUD bar and readout, named as the HUD writes it.
const SUIT_LINES := [
	["HP", "Health. It comes back slowly while fed and faster indoors; at 0 you wake at the pod."],
	["STA", "Stamina: sprinting, swinging, dodging and blocked blows spend it; it comes back at rest."],
	["O2", "Air left, as time at this pace. Indoors, by an oxygen relay or in a rover with air it reads refill."],
	["m spare / NO WAY BACK", "How far you can still walk out and make it back to air (pod, base, relay or rover)."],
	["LEAK×n", "The suit is cracked and air leaks faster with every crack. Patch it (H) with a Suit Patch."],
	["HEAT / COOL", "The suit's reserve against the cold (HEAT) or Cinder's sun (COOL). Empty, it hurts."],
	["BASE AIR", "Your rooms' air when life support is short of power: time until it runs out."],
	["ROVER AIR", "The rover's air tank, which tops up your suit while you drive."],
	["TRAUMA ×n", "Weakened after dying: less health and stamina until the time runs out."],
]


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
	for spec: Array in [["Resume", resume], ["Save now", save_now], ["Save and quit to title", to_title], ["Save and quit the game", quit_game]]:
		var sig: Signal = spec[1]
		var item := MenuItem.new(spec[0], func() -> void: sig.emit())
		items.append(item)
		col.add_child(item)
	for spec: Array in [["Settings", "settings"], ["Controls", "controls"], ["Suit display", "suit"]]:
		var id: String = spec[1]
		var item := MenuItem.new(spec[0], func() -> void: show_page("" if page == id else id))
		items.append(item)
		col.add_child(item)
	# Settings open at the right like the other pages (they no longer fit under the entries).
	_settings_box.anchor_left = 0.42
	_settings_box.anchor_right = 0.97
	_settings_box.anchor_top = 0.16
	_settings_box.anchor_bottom = 0.95
	_settings_box.add_theme_constant_override("separation", 12)
	_settings_box.visible = false
	add_child(_settings_box)
	var st := Label.new()
	st.text = "SETTINGS"
	st.add_theme_font_override(&"font", SuitTheme.face(800, 6))
	st.add_theme_font_size_override(&"font_size", 26)
	_settings_box.add_child(st)
	settings.custom_minimum_size.x = 420
	_settings_box.add_child(SettingsPanel.scrolled(settings))
	_page_box.anchor_left = 0.42
	_page_box.anchor_right = 0.97
	_page_box.anchor_top = 0.16
	_page_box.anchor_bottom = 0.95
	_page_box.add_theme_constant_override("separation", 12)
	_page_box.visible = false
	add_child(_page_box)
	_page_title.add_theme_font_override(&"font", SuitTheme.face(800, 6))
	_page_title.add_theme_font_size_override(&"font_size", 26)
	_page_box.add_child(_page_title)
	_page_grid.columns = 3
	_page_grid.add_theme_constant_override("h_separation", 28)
	_page_box.add_child(_page_grid)


## Show the world's Hardship mode (an id from Hardship.MODES) and, from v12 T7, its tuning (see Hardship.describe).
func show_hardship(mode: String, tuning: Dictionary = {}) -> void:
	hardship.text = "%s — %s" % [Hardship.describe(mode, tuning), Hardship.MODES[mode].about]
	hardship.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Open a page at the right ("controls" or "suit"), or close it ("").
func show_page(id: String) -> void:
	page = id
	match id:
		"controls":
			_page_title.text = "CONTROLS"
			page_rows = Controls.rows()
			page_rows.push_front(PackedStringArray(["", "KEYBOARD AND MOUSE", "PAD"]))
		"suit":
			_page_title.text = "SUIT DISPLAY"
			page_rows = []
			for line: Array in SUIT_LINES:
				page_rows.append(PackedStringArray([line[0], line[1], ""]))
		"", "settings":
			page_rows = []
		_:
			push_error("PauseMenu.show_page: no page %s" % id)
			return
	_page_box.visible = id != "" and id != "settings"
	_settings_box.visible = id == "settings"
	for child in _page_grid.get_children():
		child.queue_free()
	_page_grid.columns = 3 if id == "controls" else 2
	_page_grid.add_theme_constant_override("v_separation", 4 if id == "controls" else 12)
	for row in page_rows:
		for k in _page_grid.columns:
			var cell := Label.new()
			cell.text = row[k]
			cell.add_theme_font_size_override("font_size", 15)
			cell.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			cell.add_theme_color_override("font_color", SuitTheme.DIM if k > 0 or row[0] == "" else Color.WHITE)
			if id == "suit" and k == 1:
				cell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				cell.custom_minimum_size.x = 460
			_page_grid.add_child(cell)


func toggle() -> void:
	visible = not visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
	if visible:
		items[0].grab_focus()
	else:
		show_page("")
