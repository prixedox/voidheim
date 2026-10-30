## On-screen readouts: health, stamina and oxygen bars, and a line for messages that fades.
class_name Hud
extends CanvasLayer

const MESSAGE_SECONDS := 4.0

var _bars := {}
var _message := Label.new()
var _hint := Label.new()
var _planet := Label.new()
var _goal := Label.new()
var _meals := Label.new()
var _boss_box := VBoxContainer.new()
var _boss_name := Label.new()
var _boss_bar := ProgressBar.new()
var _message_left := 0.0


func _ready() -> void:
	var box := VBoxContainer.new()
	box.position = Vector2(24, 0)
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_top = -134
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_meals.add_theme_color_override("font_outline_color", Color.BLACK)
	_meals.add_theme_constant_override("outline_size", 5)
	_meals.add_theme_font_size_override("font_size", 14)
	box.add_child(_meals)
	for spec: Array in [["health", Color(0.85, 0.25, 0.25)], ["stamina", Color(0.95, 0.75, 0.25)], ["oxygen", Color(0.35, 0.8, 1.0)]]:
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(260, 16)
		bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		bar.show_percentage = false
		var fill := StyleBoxFlat.new()
		fill.bg_color = spec[1]
		fill.set_corner_radius_all(6)
		var back := StyleBoxFlat.new()
		back.bg_color = Color(0, 0, 0, 0.45)
		back.set_corner_radius_all(6)
		back.border_color = Color(1, 1, 1, 0.08)
		back.set_border_width_all(1)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", back)
		box.add_child(bar)
		_bars[spec[0]] = bar
	_boss_box.anchor_left = 0.5
	_boss_box.anchor_right = 0.5
	_boss_box.offset_left = -300
	_boss_box.offset_right = 300
	_boss_box.offset_top = 24
	_boss_box.visible = false
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.add_theme_font_size_override("font_size", 24)
	_boss_name.add_theme_color_override("font_outline_color", Color.BLACK)
	_boss_name.add_theme_constant_override("outline_size", 6)
	_boss_box.add_child(_boss_name)
	_boss_bar.custom_minimum_size = Vector2(600, 14)
	_boss_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.2, 0.15)
	_boss_bar.add_theme_stylebox_override("fill", fill)
	_boss_box.add_child(_boss_bar)
	add_child(_boss_box)
	_hint.anchor_left = 1.0
	_hint.anchor_right = 1.0
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	# Sized to its text, growing up and left from the corner.
	_hint.offset_left = -24
	_hint.offset_right = -24
	_hint.offset_top = -24
	_hint.offset_bottom = -24
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 5)
	add_child(_hint)
	_planet.anchor_left = 1.0
	_planet.anchor_right = 1.0
	_planet.offset_left = -24
	_planet.offset_right = -24
	_planet.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_planet.offset_top = 20
	_planet.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_planet.add_theme_color_override("font_outline_color", Color.BLACK)
	_planet.add_theme_constant_override("outline_size", 5)
	add_child(_planet)
	_goal.position = Vector2(24, 20)
	# Text over the world sits on soft dark panels, so it reads on bright sand and in the night alike.
	_hint.visible = false
	_meals.visible = false
	for l: Label in [_goal, _planet, _hint, _meals]:
		var panel := StyleBoxFlat.new()
		panel.bg_color = Color(0.03, 0.03, 0.05, 0.42)
		panel.set_corner_radius_all(6)
		panel.set_content_margin_all(8)
		panel.content_margin_left = 12
		panel.content_margin_right = 12
		l.add_theme_stylebox_override("normal", panel)
	_goal.add_theme_color_override("font_outline_color", Color.BLACK)
	_goal.add_theme_constant_override("outline_size", 5)
	add_child(_goal)
	_message.anchor_left = 0.5
	_message.anchor_right = 0.5
	_message.anchor_top = 0.72
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_font_size_override("font_size", 22)
	_message.add_theme_color_override("font_outline_color", Color.BLACK)
	_message.add_theme_constant_override("outline_size", 6)
	add_child(_message)


## The meals you're on, above the bars: each food and the minutes it has left.
func show_meals(meals: Dictionary) -> void:
	var parts := PackedStringArray()
	for id: String in meals:
		parts.append("%s %dm" % [Items.display_name(id), ceili(float(meals[id]) / 60.0)])
	_meals.text = "  ·  ".join(parts)
	_meals.visible = not parts.is_empty()


func show_vitals(v: Vitals) -> void:
	_set_bar("health", v.health, v.max_health)
	_set_bar("stamina", v.stamina, v.max_stamina)
	_set_bar("oxygen", v.oxygen, v.max_oxygen)


## A boss's name and health across the top, or nothing when no boss is up.
func show_boss(boss_name: String, hp: float, max_hp: float) -> void:
	_boss_box.visible = boss_name != ""
	_boss_name.text = boss_name
	_boss_bar.max_value = max_hp
	_boss_bar.value = hp


## The planet's terraforming: index, stage, and each value with its rate per second.
func show_planet(values: Dictionary, rates: Dictionary, supplied: float, demanded: float, stored: float, capacity: float) -> void:
	var stage: Array = Terraform.STAGES[Terraform.stage_index(values)]
	var lines: PackedStringArray = ["TI %s · %s" % [_short(Terraform.ti(values)), stage[1]]]
	for k: String in ["heat", "pressure", "oxygen", "biomass"]:
		lines.append("%s %s  +%.1f/s" % [k.capitalize(), _short(float(values.get(k, 0.0))), float(rates.get(k, 0.0))])
	if demanded > 0.0 or supplied > 0.0:
		var short := supplied < demanded and stored <= 0.0
		lines.append("Power %d / %d kW%s" % [int(supplied), int(demanded), "  LOW" if short else ""])
		if capacity > 0.0:
			lines.append("Batteries %d%%" % int(100.0 * stored / capacity))
	_planet.text = "\n".join(lines)


static func _short(v: float) -> String:
	if v >= 1000000.0:
		return "%.2fM" % (v / 1000000.0)
	if v >= 1000.0:
		return "%.1fk" % (v / 1000.0)
	return "%d" % int(v)


## The goal you're on, with how to reach it, top left; "" when they're all done.
func show_goal(text: String) -> void:
	_goal.text = text
	_goal.visible = text != ""


## A standing hint in the corner (build mode's controls), or "" for none.
func hint(text: String) -> void:
	_hint.text = text
	_hint.visible = text != ""


func message(text: String) -> void:
	_message.text = text
	_message_left = MESSAGE_SECONDS


func _process(delta: float) -> void:
	_message_left -= delta
	_message.modulate.a = clampf(_message_left, 0.0, 1.0)


func _set_bar(bar_name: String, value: float, max_value: float) -> void:
	var bar: ProgressBar = _bars[bar_name]
	bar.max_value = max_value
	bar.value = value
