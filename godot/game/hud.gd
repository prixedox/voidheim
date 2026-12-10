## The suit's display: labelled, segmented health, stamina and air (air as time left, with an alarm that
## quickens as it runs out), a compass strip with what you steer by, a red mark on the side a blow came
## from, the screen closing in when you're near death, and a line for messages that fades.
class_name Hud
extends CanvasLayer

const MESSAGE_SECONDS := 4.0
## The widest a message line runs before it wraps (pixels of the 1280-wide canvas).
## v14 W2: the goal, the warning and the one-time tip stand in one column down the top left, this wide, so
## they never cover the middle of the view (the pilot, what it aims at, a boss) or each other.
const NOTICE_WIDTH := 420.0
## A one-time hint (see Hints) stays this long, in its own panel, so a pickup's message can't wipe it.
const TIP_SECONDS := 9.0
## A hit's red mark fades over this long (seconds).
const HIT_MARK_SECONDS := 0.9

## The air alarm the display shows now (Vitals.Air); read by checks.
var air_stage := Vitals.Air.FINE
## How far the screen has closed in, 0 … 1; read by checks.
var danger := 0.0

var _bars := {}
var _tags := {}
var _values := {}
var _message := Label.new()
## The column holding _goal over _message over _tip (NOTICE_WIDTH).
var _notices := VBoxContainer.new()
var _tip := Label.new()
var _tip_left := 0.0
## Hints waiting their turn: two can come due in the same moment, and neither may be lost.
var _tips: Array[String] = []
var _hint := Label.new()
## The goal and hint as written (for the keyboard), kept to rewrite when the device changes.
var _raw_hint := ""
var _raw_goal := ""
var _planet := Label.new()
var _goal := Label.new()
var _meals := Label.new()
## The suit module fitted, as a small tag over the bars; it flares while the jump jet burns.
## Made in _ready (by _small_label); v14 I1: not made here too, where the first one was left over, a node
## never freed with each world.
var _module: Label
var _boss_box := VBoxContainer.new()
var _boss_name := Label.new()
var _boss_bar := ProgressBar.new()
var _message_left := 0.0
## Seconds since the message showing now first appeared, for its fade-in.
var _message_age := 0.0
## The world you stand on (SolarSystem.BODIES name), heading the planet panel; set by main.
var world_name := ""
var _compass := Compass.new()
var _hits := HitMarks.new()
var _lock := LockMark.new()
var _room_air := Label.new()
var _rover_tank := Label.new()
var _ship_power := Label.new()
var _vignette := ColorRect.new()
## The vitals' pane, faded a little at home (v13 W3).
var _vitals_pane: PanelContainer
## Seconds left of the spare-metres readout's pulse, and how many pulses there have been (v13 W4).
var _pulse_left := 0.0
var pulses := 0


func _ready() -> void:
	# Standing texts name the pad's buttons once a pad is in use, and the keys again after.
	Controls.device_changed.connect(func(_pad: bool) -> void:
		show_goal(_raw_goal)
		hint(_raw_hint))
	# The suit's vitals on their own pane of glass, bottom left, growing upward.
	var pane := PanelContainer.new()
	pane.add_theme_stylebox_override(&"panel", SuitTheme.panel(Color(SuitTheme.INK, 0.62), 3))
	pane.anchor_top = 1.0
	pane.anchor_bottom = 1.0
	pane.offset_left = 20
	pane.offset_top = -20
	pane.offset_bottom = -20
	pane.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pane)
	_vitals_pane = pane
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	pane.add_child(box)
	_meals.add_theme_color_override("font_outline_color", Color.BLACK)
	_meals.add_theme_constant_override("outline_size", 5)
	_meals.add_theme_font_size_override("font_size", 14)
	box.add_child(_meals)
	_module = _small_label("", SuitTheme.TRIM)
	_module.add_theme_font_override(&"font", SuitTheme.face(700, 2))
	_module.visible = false
	box.add_child(_module)
	for spec: Array in [["health", "HP", Color(0.9, 0.3, 0.28)], ["stamina", "STA", Color(0.95, 0.75, 0.25)], ["oxygen", "O2", Color(0.35, 0.8, 1.0)], ["heat", "HEAT", Color(1.0, 0.55, 0.3)]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var tag := _small_label(spec[1], SuitTheme.DIM)
		tag.add_theme_font_override(&"font", SuitTheme.face(700, 2))
		tag.custom_minimum_size.x = 48
		row.add_child(tag)
		var bar := SegBar.new()
		bar.color = Access.color(_palette, spec[0])
		bar.custom_minimum_size = Vector2(240, 14)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		var value := _small_label("", SuitTheme.TEXT)
		value.custom_minimum_size.x = 150
		row.add_child(value)
		box.add_child(row)
		_bars[spec[0]] = bar
		_tags[spec[0]] = tag
		_values[spec[0]] = value
	# Behind everything else: the edge of the screen darkening and reddening as death gets near.
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = Shader.new()
	vm.shader.code = """shader_type canvas_item;
uniform float amount = 0.0;
void fragment() {
	vec2 d = UV - 0.5;
	d.x *= 1.6;
	float edge = smoothstep(0.75 - amount * 0.45, 0.95, length(d) * 1.4);
	COLOR = vec4(0.25, 0.0, 0.0, edge * amount);
}"""
	_vignette.material = vm
	add_child(_vignette)
	move_child(_vignette, 0)
	_hits.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hits)
	# Under the planet panel: the base's air counting down while life support is short of power.
	_room_air.anchor_left = 1.0
	_room_air.anchor_right = 1.0
	_room_air.offset_left = -360
	_room_air.offset_right = -24
	_room_air.offset_top = 200
	_room_air.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_room_air.add_theme_color_override("font_color", Color(1.0, 0.4, 0.3))
	_room_air.add_theme_color_override("font_outline_color", Color.BLACK)
	_room_air.add_theme_constant_override("outline_size", 5)
	_room_air.add_theme_font_size_override("font_size", 18)
	_room_air.visible = false
	add_child(_room_air)
	_rover_tank.anchor_left = 1.0
	_rover_tank.anchor_right = 1.0
	_rover_tank.offset_left = -360
	_rover_tank.offset_right = -24
	_rover_tank.offset_top = 226
	_rover_tank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rover_tank.add_theme_color_override("font_outline_color", Color.BLACK)
	_rover_tank.add_theme_constant_override("outline_size", 5)
	_rover_tank.add_theme_font_size_override("font_size", 18)
	_rover_tank.visible = false
	add_child(_rover_tank)
	for prop: String in ["anchor_left", "anchor_right", "offset_left", "offset_right", "horizontal_alignment"]:
		_ship_power.set(prop, _rover_tank.get(prop))
	_ship_power.offset_top = 250
	_ship_power.add_theme_color_override("font_outline_color", Color.BLACK)
	_ship_power.add_theme_constant_override("outline_size", 5)
	_ship_power.add_theme_font_size_override("font_size", 18)
	_ship_power.visible = false
	add_child(_ship_power)
	_lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lock.visible = false
	add_child(_lock)
	_compass.anchor_left = 0.5
	_compass.anchor_right = 0.5
	_compass.offset_left = -280
	_compass.offset_right = 280
	_compass.offset_top = 14
	_compass.offset_bottom = 54
	_compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_compass)
	_boss_box.anchor_left = 0.5
	_boss_box.anchor_right = 0.5
	# Narrow enough to clear the goal's column on the left and the planet panel on the right (W2).
	_boss_box.offset_left = -170
	_boss_box.offset_right = 170
	_boss_box.offset_top = 64
	_boss_box.visible = false
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.add_theme_font_size_override("font_size", 24)
	_boss_name.add_theme_font_override(&"font", SuitTheme.face(700, 6))
	_boss_name.add_theme_color_override("font_outline_color", Color.BLACK)
	_boss_name.add_theme_constant_override("outline_size", 6)
	_boss_box.add_child(_boss_name)
	_boss_bar.custom_minimum_size = Vector2(340, 14)
	_boss_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.2, 0.15)
	_boss_bar.add_theme_stylebox_override("fill", fill)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(SuitTheme.INK, 0.7)
	track.border_width_bottom = 1
	track.border_color = SuitTheme.TRIM
	_boss_bar.add_theme_stylebox_override("background", track)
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
	# Text over the world sits on soft dark panels, so it reads on bright sand and in the night alike.
	_hint.visible = false
	_meals.visible = false
	for l: Label in [_goal, _planet, _hint, _meals]:
		l.add_theme_stylebox_override("normal", SuitTheme.panel(Color(SuitTheme.INK, 0.62), 3))
	_goal.add_theme_font_size_override("font_size", 15)
	_planet.add_theme_font_size_override("font_size", 15)
	_goal.add_theme_color_override("font_outline_color", Color.BLACK)
	_goal.add_theme_constant_override("outline_size", 5)
	# Wrapped at the column's width, so a long goal grows down, never into a boss's bar.
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notices.position = Vector2(20, 64)
	_notices.custom_minimum_size.x = NOTICE_WIDTH
	_notices.add_theme_constant_override("separation", 8)
	_notices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_notices)
	_notices.add_child(_goal)
	# Bounded and wrapped, on its own soft panel, so a long warning never runs off either edge (it did:
	# "...urn back! Your air barely reaches..."); under the goal, clear of the view (W2).
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.add_theme_stylebox_override("normal", SuitTheme.panel(Color(SuitTheme.INK, 0.55), 3))
	_message.add_theme_font_size_override("font_size", 18)
	_message.add_theme_font_override(&"font", SuitTheme.face(600, 1))
	_message.add_theme_color_override("font_outline_color", Color.BLACK)
	_message.add_theme_constant_override("outline_size", 6)
	_notices.add_child(_message)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.add_theme_font_size_override("font_size", 17)
	_tip.add_theme_stylebox_override("normal", SuitTheme.panel(Color(SuitTheme.INK, 0.72), 3))
	_tip.modulate.a = 0.0
	_tip.visible = false
	_notices.add_child(_tip)


## Above the bars: Trauma if you're weakened, and the meals you're on, each with the minutes it has left.
func show_meals(meals: Dictionary, trauma: Dictionary, rested := 0.0, comfort := 0, stims := {}) -> void:
	var parts := PackedStringArray()
	if rested > 0.0:
		parts.append("RESTED %dm (comfort %d)" % [ceili(rested / 60.0), comfort])
	if int(trauma.stacks) > 0:
		parts.append("TRAUMA ×%d %d:%02d" % [trauma.stacks, int(trauma.left) / 60, int(trauma.left) % 60])
	for id: String in meals:
		parts.append("%s %dm" % [Items.display_name(id), ceili(float(meals[id]) / 60.0)])
	for id: String in stims:
		parts.append("%s %dm" % [Items.display_name(id).to_upper(), ceili(float(stims[id]) / 60.0)])
	_meals.text = "  ·  ".join(parts)
	_meals.visible = not parts.is_empty()


## The fitted suit module (see Modules), "" for none; `burning` while the jump jet fires.
func show_module(id: String, burning: bool) -> void:
	_module.visible = id != ""
	if _module.visible:
		_module.text = "MODULE  ◆ %s" % Items.display_name(id).to_upper()
		_module.add_theme_color_override("font_color", Color(1.0, 0.93, 0.6) if burning else SuitTheme.TRIM)


## The module tag's text, empty while hidden; read by checks.
func module_text() -> String:
	return _module.text if _module.visible else ""


## The vitals, with `air_left` the seconds of air at the current drain (INF while it refills).
## `air_left` and `heat_left` are the seconds until air and the heat reserve run out (INF when they don't
## fall).
## `spare` is how many metres you can still walk and make it back to air (INF while air isn't running down).
func show_vitals(v: Vitals, air_left: float, heat_left: float, spare: float) -> void:
	_set_bar("health", v.health, v.max_health, "%d" % ceili(v.health))
	_set_bar("stamina", v.stamina, v.max_stamina, "%d" % ceili(v.stamina))
	air_stage = Vitals.air_alarm(air_left)
	var air_text := "refill" if air_left == INF else "%d:%02d" % [int(air_left) / 60, int(air_left) % 60]
	if v.breach > 0:
		air_text += "  LEAK×%d" % (v.breach + 1)
	if spare != INF:
		air_text += "  NO WAY BACK" if spare < 0.0 else "  %d m spare" % int(spare)
	_set_bar("oxygen", v.oxygen, v.max_oxygen, air_text)
	(_values.oxygen as Label).add_theme_color_override("font_color", Color(1.0, 0.45, 0.35) if v.breach > 0 else Color.WHITE)
	(_bars.oxygen as SegBar).warn = air_stage != Vitals.Air.FINE or (v.breach > 0 and air_left != INF) or spare < Expedition.TURN_BACK
	(_bars.health as SegBar).warn = v.health < v.max_health * 0.25
	_set_bar("heat", v.heat, Cold.MAX, "fine" if heat_left == INF else "CRITICAL" if v.heat <= 0.0 else "%d:%02d" % [int(heat_left) / 60, int(heat_left) % 60])
	(_bars.heat as SegBar).warn = heat_left != INF and heat_left < 30.0
	var near_death := clampf(1.0 - v.health / (v.max_health * 0.35), 0.0, 1.0)
	var suffocating := 0.0 if air_left == INF else clampf(1.0 - air_left / Vitals.AIR_CRITICAL, 0.0, 1.0)
	# The cold or the heat closing in darkens the edges too, from 30 s of reserve left.
	var exposed := 0.0 if heat_left == INF else clampf(1.0 - heat_left / 30.0, 0.0, 1.0)
	danger = maxf(maxf(near_death, suffocating), exposed)
	(_vignette.material as ShaderMaterial).set_shader_parameter("amount", danger)


## The compass strip: `yaw` the view's turn, `at` where you stand, `markers` as the world map's
## [{at: Vector2 (x, z), color, label}].
func show_compass(yaw: float, at: Vector3, markers: Array) -> void:
	_compass.heading = -yaw
	_compass.at = Vector2(at.x, at.z)
	_compass.markers = markers
	_compass.queue_redraw()


## A blow landed from `angle` radians off where the camera faces (0 ahead, positive to the right).
func hit_from(angle: float) -> void:
	_hits.marks.append([angle, HIT_MARK_SECONDS])


## Brackets round the creature you're locked onto, at `at` on screen; hidden when `locked` is false.
func show_lock(locked: bool, at: Vector2) -> void:
	_lock.visible = locked
	_lock.position = at - _lock.size * 0.5


## Name the thermal gauge for this body: HEAT where cold is the danger, COOL where heat is.
func set_gauge_name(gauge: String) -> void:
	(_tags.heat as Label).text = gauge


## The base's air left while life support is short of power, in seconds; INF hides it.
func show_room_air(seconds: float) -> void:
	_room_air.visible = seconds != INF
	if _room_air.visible:
		_room_air.text = "BASE AIR %d:%02d  POWER SHORT" % [int(seconds) / 60, int(seconds) % 60]


## The rover's air tank while you ride one, as a share of full (0 … 1); below 0 hides it.
func show_rover_tank(share: float) -> void:
	_rover_tank.visible = share >= 0.0
	if _rover_tank.visible:
		_rover_tank.text = "CABIN AIR %d%%" % roundi(share * 100.0) if share > 0.0 else "CABIN AIR EMPTY"
		_rover_tank.add_theme_color_override("font_color", SuitTheme.TRIM if share > 0.2 else Color(1.0, 0.4, 0.3))


## The power readout of the ship you fly (`Ship.power_text`); empty hides it.
func show_ship_power(text: String) -> void:
	_ship_power.visible = text != ""
	if _ship_power.visible:
		_ship_power.text = text
		_ship_power.add_theme_color_override("font_color", Color(1.0, 0.4, 0.3) if text.contains("SHORT") else SuitTheme.TRIM)


## The ship power readout's text, empty while hidden; read by checks.
func ship_power_text() -> String:
	return _ship_power.text if _ship_power.visible else ""


## The rover tank readout's text, empty while hidden; read by checks.
func rover_tank_text() -> String:
	return _rover_tank.text if _rover_tank.visible else ""


## Whether the base-air countdown shows; read by checks.
func room_air_shown() -> bool:
	return _room_air.visible


## Whether the lock brackets show; read by checks.
func lock_shown() -> bool:
	return _lock.visible


## A boss's name and health across the top, or nothing when no boss is up.
func show_boss(boss_name: String, hp: float, max_hp: float) -> void:
	_boss_box.visible = boss_name != ""
	_boss_name.text = boss_name
	_boss_bar.max_value = max_hp
	_boss_bar.value = hp


## The planet's terraforming: index, stage, and each value with its rate per second.
## `kept_day` is the day of keeping the finished world alive (see Pressure), 0 before the ending.
func show_planet(values: Dictionary, rates: Dictionary, supplied: float, demanded: float, stored: float, capacity: float, kept_day: int) -> void:
	var stage: Array = Terraform.STAGES[Terraform.stage_index(values)]
	var lines: PackedStringArray = ["%sTI %s · %s" % ["%s  ·  " % world_name.to_upper() if world_name != "" else "", _short(Terraform.ti(values)), stage[1]]]
	for k: String in ["heat", "pressure", "oxygen", "biomass"]:
		lines.append("%s %s  +%.1f/s" % [k.capitalize(), _short(float(values.get(k, 0.0))), float(rates.get(k, 0.0))])
	# Cinder's sunshades: how far the lava has crusted over.
	if values.has("shade") or rates.has("shade"):
		lines.append("Shade %d%%  +%.1f/s" % [roundi(100.0 * Terraform.crust(values)), float(rates.get("shade", 0.0))])
	if demanded > 0.0 or supplied > 0.0:
		var short := supplied < demanded and stored <= 0.0
		lines.append("Power %d / %d kW%s" % [int(supplied), int(demanded), "  LOW" if short else ""])
		if capacity > 0.0:
			lines.append("Batteries %d%%" % int(100.0 * stored / capacity))
	if kept_day > 0:
		lines.append("Kept alive: day %d" % kept_day)
	_planet.text = "\n".join(lines)


static func _short(v: float) -> String:
	if v >= 1000000.0:
		return "%.2fM" % (v / 1000000.0)
	if v >= 1000.0:
		return "%.1fk" % (v / 1000.0)
	return "%d" % int(v)


## The goal you're on, with how to reach it, top left; "" when they're all done.
func show_goal(text: String) -> void:
	_raw_goal = text
	_goal.text = Controls.glyphs(text)
	_goal.visible = text != ""


## A standing hint in the corner (build mode's controls), or "" for none.
func hint(text: String) -> void:
	_raw_hint = text
	_hint.text = Controls.glyphs(text)
	_hint.visible = text != ""


func message(text: String) -> void:
	var shown := Controls.glyphs(text)
	# The same words again only keep it up; new ones fade in afresh.
	if shown != _message.text or _message_left <= 0.0:
		_message_age = 0.0
	_message.text = shown
	_message_left = MESSAGE_SECONDS


## Show a one-time hint for TIP_SECONDS, after any already showing or waiting.
func tip(text: String) -> void:
	_tips.append(text)
	if _tip_left <= 0.0:
		_next_tip()


## Drop the hint showing and any waiting.
func clear_tips() -> void:
	_tips.clear()
	_tip_left = 0.0
	_tip.modulate.a = 0.0


func _next_tip() -> void:
	_tip.text = Controls.glyphs(_tips.pop_front())
	_tip_left = TIP_SECONDS


## The hint on screen now, or "".
func tip_showing() -> String:
	return _tip.text if _tip_left > 0.0 else ""


## v12 T3: sound captions on or off, shown low in the middle, newest at the bottom, a few at once.
var captions_on := false
## Made with the first caption: v14 I1, one made up front and never shown (captions off) was a node never
## freed with each world.
var _captions: VBoxContainer
## Captions showing now: [label, seconds left]; read by checks through captions_shown().
var _caption_rows: Array = []
var _palette := "normal"


## Show a sound's caption (Audio.captioned), when captions are on; the same caption showing is renewed.
func caption(text: String) -> void:
	if not captions_on or text == "":
		return
	if _captions == null:
		_captions = VBoxContainer.new()
		_captions.anchor_left = 0.5
		_captions.anchor_right = 0.5
		_captions.anchor_top = 0.84
		_captions.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_captions.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_captions.alignment = BoxContainer.ALIGNMENT_END
		add_child(_captions)
	for row: Array in _caption_rows:
		if (row[0] as Label).text == text:
			row[1] = Access.CAPTION_SECONDS
			return
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_stylebox_override("normal", SuitTheme.panel(Color(SuitTheme.INK, 0.6), 3))
	_captions.add_child(l)
	_caption_rows.append([l, Access.CAPTION_SECONDS])
	while _caption_rows.size() > 3:
		(_caption_rows.pop_front()[0] as Label).queue_free()


func captions_shown() -> PackedStringArray:
	var out := PackedStringArray()
	for row: Array in _caption_rows:
		out.append((row[0] as Label).text)
	return out


## v12 T3: the bars' colours from palette `name` (Access.PALETTES).
func set_palette(name: String) -> void:
	_palette = name
	for key: String in _bars:
		(_bars[key] as SegBar).color = Access.color(name, key)
		(_bars[key] as SegBar).queue_redraw()


func _process(delta: float) -> void:
	if _pulse_left > 0.0:
		_pulse_left = maxf(0.0, _pulse_left - delta)
		var k := sin(PI * _pulse_left / Breath.EDGE_PULSE)
		(_values.oxygen as Label).modulate = Color.WHITE.lerp(Color(0.55, 1.6, 1.3), k)
	for i in range(_caption_rows.size() - 1, -1, -1):
		_caption_rows[i][1] -= delta
		var l := _caption_rows[i][0] as Label
		l.modulate.a = clampf(_caption_rows[i][1], 0.0, 1.0)
		if _caption_rows[i][1] <= 0.0:
			l.queue_free()
			_caption_rows.remove_at(i)
	_message_left -= delta
	# Each fades in over a fifth of a second as it appears (so a new one catches the eye) and out over its last.
	_message_age += delta
	_message.modulate.a = clampf(minf(_message_left, _message_age * 5.0), 0.0, 1.0)
	_message.visible = _message_left > 0.0 and _message.text != ""
	_tip_left -= delta
	if _tip_left <= 0.0 and not _tips.is_empty():
		_next_tip()
	_tip.modulate.a = clampf(minf(_tip_left, (TIP_SECONDS - _tip_left) * 5.0), 0.0, 1.0)
	_tip.visible = _tip_left > 0.0


func _set_bar(bar_name: String, value: float, max_value: float, text: String) -> void:
	var bar: SegBar = _bars[bar_name]
	if bar.value != value or bar.max_value != max_value:
		bar.value = value
		bar.max_value = max_value
		bar.queue_redraw()
	(_values[bar_name] as Label).text = text


func _small_label(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	return l


## A bar of separate cells, like a suit readout; it blinks when `warn` is set.
class SegBar extends Control:
	const CELLS := 20
	var value := 1.0
	var max_value := 1.0
	var color := Color.WHITE
	var warn := false

	func _process(_delta: float) -> void:
		if warn:
			queue_redraw()

	func _draw() -> void:
		var gap := 2.0
		var w := (size.x - gap * (CELLS - 1)) / CELLS
		var filled := clampf(value / maxf(max_value, 0.001), 0.0, 1.0) * CELLS
		var lit := color
		if warn and fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25:
			lit = lit.lerp(Color.WHITE, 0.6)
		# Cells leaning forward, like the suit's own readouts.
		var lean := size.y * 0.35
		for i in CELLS:
			var x := i * (w + gap)
			draw_colored_polygon(_cell(x, w, lean), Color(1, 1, 1, 0.07))
			var part := clampf(filled - i, 0.0, 1.0)
			if part > 0.0:
				draw_colored_polygon(_cell(x, w * part, lean), lit)

	func _cell(x: float, w: float, lean: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(x + lean, 0), Vector2(x + w + lean, 0), Vector2(x + w, size.y), Vector2(x, size.y)])


## A strip of headings across the top: ticks every 15°, the four points, and markers for what you steer
## by, with their distance; things behind you sit at the ends.
class Compass extends Control:
	const SPAN := deg_to_rad(110.0)
	var heading := 0.0
	var at := Vector2.ZERO
	var markers := []

	func _x(angle: float) -> float:
		return size.x * 0.5 + clampf(wrapf(angle - heading, -PI, PI) / SPAN, -0.5, 0.5) * size.x

	func _draw() -> void:
		var font := get_theme_default_font()
		var cut := 8.0
		draw_colored_polygon(PackedVector2Array([Vector2(cut, 0), Vector2(size.x, 0), Vector2(size.x, 22 - cut), Vector2(size.x - cut, 22), Vector2(0, 22), Vector2(0, cut)]), Color(SuitTheme.INK, 0.62))
		draw_line(Vector2(cut, 22), Vector2(size.x - cut, 22), Color(SuitTheme.TRIM, 0.5), 1.0)
		for i in 24:
			var a := deg_to_rad(i * 15.0)
			if absf(wrapf(a - heading, -PI, PI)) > SPAN * 0.5:
				continue
			var x := _x(a)
			if i % 6 == 0:
				var letter: String = ["N", "E", "S", "W"][i / 6]
				draw_string(font, Vector2(x - 6, 17), letter, HORIZONTAL_ALIGNMENT_CENTER, 12, 15, SuitTheme.TRIM)
			else:
				draw_line(Vector2(x, 4 if i % 2 == 0 else 8), Vector2(x, 18), Color(1, 1, 1, 0.55), 1.0)
		draw_line(Vector2(size.x * 0.5, 0), Vector2(size.x * 0.5, 24), Color(1, 1, 1, 0.9), 2.0)
		# Labels that would overlap drop to the next row down, nearest first.
		var shown := []
		for m: Dictionary in markers:
			var d: Vector2 = (m.at as Vector2) - at
			if d.length() >= 3.0:
				shown.append([d.length(), _x(atan2(d.x, -d.y)), m])
		shown.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var taken: Array[Vector2] = []
		for s: Array in shown:
			var x: float = s[1]
			var m: Dictionary = s[2]
			var c: Color = m.color
			var label := "%s %d m" % [m.label, roundi(float(s[0]))]
			var half := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x * 0.5 + 4.0
			var row := 0
			while taken.any(func(t: Vector2) -> bool: return int(t.y) == row and absf(t.x - x) < half + 40.0):
				row += 1
			taken.append(Vector2(x, row))
			draw_colored_polygon(PackedVector2Array([Vector2(x - 5, 22), Vector2(x + 5, 22), Vector2(x, 29)]), c)
			draw_string(font, Vector2(x - 60, 40 + row * 14), label, HORIZONTAL_ALIGNMENT_CENTER, 120, 12, c)


## Red arcs at the edge of the view on the side each recent blow came from.
class HitMarks extends Control:
	var marks: Array = []

	func _process(delta: float) -> void:
		for m: Array in marks:
			m[1] -= delta
		marks = marks.filter(func(m: Array) -> bool: return m[1] > 0.0)
		queue_redraw()

	func _draw() -> void:
		var centre := size * 0.5
		var radius := minf(size.x, size.y) * 0.42
		for m: Array in marks:
			# Screen angle: 0 up, clockwise; the arc spans 50°.
			var a: float = m[0] - PI / 2
			draw_arc(centre, radius, a - 0.44, a + 0.44, 24, Color(1, 0.15, 0.1, 0.85 * m[1] / HIT_MARK_SECONDS), 10.0, true)


## Four corner brackets that slowly turn: the lock-on mark.
class LockMark extends Control:
	func _init() -> void:
		size = Vector2(44, 44)
		pivot_offset = size * 0.5

	func _process(delta: float) -> void:
		rotation += delta * 0.8

	func _draw() -> void:
		var c := Color(1.0, 0.45, 0.25, 0.95)
		var r := size.x * 0.5
		var arm := 9.0
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var p := size * 0.5 + corner * r
			draw_line(p, p - Vector2(corner.x * arm, 0), c, 2.5, true)
			draw_line(p, p - Vector2(0, corner.y * arm), c, 2.5, true)


## How at home the pilot is (0 … 1): the compass, the planet's readout and the vitals fade back, so home is
## quiet; out in the grey they are full again (v13 W3).
func quieten(home: float) -> void:
	var a := 1.0 - Breath.HOME_HUD_FADE * home
	_compass.modulate.a = a
	_planet.modulate.a = a
	if _vitals_pane != null:
		_vitals_pane.modulate.a = a


## How faded the HUD is now (1 full), for the checks.
func quiet_alpha() -> float:
	return _compass.modulate.a


## The spare-metres readout flares mint once (v13 W4: stepping out past the air's edge).
func pulse_spare() -> void:
	_pulse_left = Breath.EDGE_PULSE
	pulses += 1
