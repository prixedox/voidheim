## The journal (J): six pages over what you've done and seen (see Journal). Goals, the Holders' logs,
## a bestiary with each creature met turning slowly in a small window, every recipe searchable, the worlds
## you've walked and their stage, and plain numbers. Opened from Main with `toggle(view)`.
class_name JournalPanel
extends CanvasLayer

const GOLD := "#f2be59"
const GREY := "#a8a39a"
const RED := "#e0705a"
const GREEN := "#8fd18b"
## The bestiary's turntable: how fast the creature turns (rad/s) and the window's size.
const TURN := 0.6
const PREVIEW := Vector2i(320, 260)

var _tabs := TabContainer.new()
var _goals := RichTextLabel.new()
var _logs := RichTextLabel.new()
var _beasts := ItemList.new()
var _beast_text := RichTextLabel.new()
var _search := LineEdit.new()
var _recipes := RichTextLabel.new()
var _worlds := RichTextLabel.new()
var _stats := RichTextLabel.new()
## v13 Z2: the closest calls.
var _calls := RichTextLabel.new()
var _marks := RichTextLabel.new()
var _viewport := SubViewport.new()
var _turntable := Node3D.new()
var _camera := Camera3D.new()
var _view := {}
var _rows: Array[Dictionary] = []


func _ready() -> void:
	layer = 20
	visible = false
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -520
	panel.offset_right = 520
	panel.offset_top = -320
	panel.offset_bottom = 320
	panel.add_theme_stylebox_override("panel", SuitTheme.panel(SuitTheme.INK_SOLID))
	add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	var title := Label.new()
	title.text = "JOURNAL"
	title.add_theme_font_override("font", SuitTheme.face(700, 4))
	title.add_theme_color_override("font_color", SuitTheme.TRIM)
	col.add_child(title)
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.custom_minimum_size = Vector2(1000, 560)
	col.add_child(_tabs)
	for page: RichTextLabel in [_goals, _logs, _worlds, _stats, _calls, _recipes, _beast_text, _marks]:
		page.bbcode_enabled = true
		page.scroll_active = true
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_page("Goals", _goals)
	_add_page("Logs", _logs)
	_add_page("Bestiary", _bestiary_page())
	_add_page("Recipes", _recipes_page())
	_add_page("Worlds", _worlds)
	_add_page("Stats", _stats)
	_add_page("Close calls", _calls)
	_add_page("Achievements", _marks)
	var hint := Label.new()
	hint.text = "J or Esc closes · click a tab to turn the page"
	hint.add_theme_color_override("font_color", SuitTheme.DIM)
	col.add_child(hint)


func _add_page(name: String, page: Control) -> void:
	page.name = name
	_tabs.add_child(page)


func _bestiary_page() -> Control:
	var row := HBoxContainer.new()
	_beasts.custom_minimum_size = Vector2(240, 0)
	_beasts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_beasts.item_selected.connect(_show_beast)
	row.add_child(_beasts)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(PREVIEW)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.stretch = true
	right.add_child(frame)
	_viewport.size = PREVIEW
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	frame.add_child(_viewport)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.55, 0.6)
	env.environment.ambient_light_energy = 0.6
	_viewport.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0.0)
	sun.light_energy = 1.4
	_viewport.add_child(sun)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-2.5, 2.0, -2.5)
	rim.light_color = SuitTheme.TRIM
	rim.light_energy = 1.2
	rim.omni_range = 8.0
	_viewport.add_child(rim)
	_viewport.add_child(_turntable)
	_viewport.add_child(_camera)
	right.add_child(_beast_text)
	return row


func _recipes_page() -> Control:
	var col := VBoxContainer.new()
	_search.placeholder_text = "Search recipes: a name, an ingredient or a station"
	_search.text_changed.connect(func(_t: String) -> void: _fill_recipes())
	col.add_child(_search)
	col.add_child(_recipes)
	return col


## Open (filled from `view`, see Main._journal_view) or close.
func toggle(view: Dictionary) -> void:
	visible = not visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
	if visible:
		show_view(view)
	else:
		_clear_turntable()


## Fill every page from `view`: {goal, logs, stats, milestone, body, planets, terrain}.
func show_view(view: Dictionary) -> void:
	_view = view
	_goals.text = goals_text(int(view.goal))
	_logs.text = LogPanel._logs(view.logs)
	_fill_bestiary()
	_fill_recipes()
	_worlds.text = worlds_text(view.body, view.planets, view.stats)
	_stats.text = stats_text(view.stats)
	_calls.text = calls_text(view.stats)
	_marks.text = achievements_text(view.get("achievements", PackedStringArray()))


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		toggle(_view)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if visible:
		_turntable.rotate_y(TURN * delta)


static func goals_text(at: int) -> String:
	var parts: PackedStringArray = ["[color=%s][b]GOALS[/b][/color]\n" % GOLD]
	if at < Goals.LIST.size():
		var g: Array = Goals.LIST[at]
		parts.append("[b]Now:[/b] %s\n[color=%s]%s[/color]\n" % [g[1], GREY, g[2]])
	else:
		parts.append("[b]Every goal is done.[/b]\n")
	parts.append("[color=%s][b]Done (%d of %d)[/b][/color]" % [GOLD, mini(at, Goals.LIST.size()), Goals.LIST.size()])
	for i in range(mini(at, Goals.LIST.size()) - 1, -1, -1):
		parts.append("[color=%s]✓[/color] %s" % [GREEN, Goals.LIST[i][1]])
	if at < Goals.LIST.size() - 1:
		parts.append("\n[color=%s]%d more after this one.[/color]" % [GREY, Goals.LIST.size() - at - 1])
	return "\n".join(parts)


func _fill_bestiary() -> void:
	_beasts.clear()
	_rows = Journal.bestiary(_view.stats)
	for r in _rows:
		_beasts.add_item("%s%s" % [r.name, "  ×%d" % r.killed if r.killed > 0 else ""])
	if _rows.is_empty():
		_clear_turntable()
		var n := Journal.bestiary_count(_view.stats)
		_beast_text.text = "[color=%s]No creature met yet (0 of %d). Anything that comes near is written down here.[/color]" % [GREY, n.y]
		return
	_beasts.select(0)
	_show_beast(0)


func _show_beast(i: int) -> void:
	var r: Dictionary = _rows[i]
	_beast_text.text = beast_text(r, Journal.bestiary_count(_view.stats))
	_clear_turntable()
	var terrain: TerrainGen = _view.get("terrain")
	if terrain == null:
		return
	var c := Creature.new(r.kind, terrain, null)
	c.puppet = true
	_turntable.add_child(c)
	# A still body on the turntable: its own walk would plant its feet on the world's ground.
	c.set_physics_process(false)
	c.set_process(false)
	c.collision_layer = 0
	var size := float(Creatures.DEFS[r.kind].size)
	_camera.position = Vector3(0, 0.9 * size, 2.3 * size)
	_camera.look_at(Vector3(0, 0.4 * size, 0))


func _clear_turntable() -> void:
	for child in _turntable.get_children():
		child.queue_free()
	_turntable.rotation = Vector3.ZERO


static func beast_text(r: Dictionary, count: Vector2i) -> String:
	var parts: PackedStringArray = ["[color=%s][b]%s[/b][/color]  [color=%s](%d of %d met)[/color]" % [GOLD, String(r.name).to_upper(), GREY, count.x, count.y]]
	parts.append("Health %d · hits for %d · killed %d" % [int(r.hp), int(r.damage), r.killed])
	parts.append("[b]Habits:[/b] %s" % ", ".join(r.traits))
	parts.append("[b]Drops:[/b] %s" % (", ".join(r.drops) if not (r.drops as PackedStringArray).is_empty() else "nothing"))
	parts.append("[color=%s][b]How to beat it:[/b][/color] %s" % [GREEN, r.weak])
	return "\n".join(parts)


func _fill_recipes() -> void:
	if _view.is_empty():
		return
	_recipes.text = recipes_text(Journal.recipes(_search.text, int(_view.milestone)))


static func recipes_text(rows: Array[Dictionary]) -> String:
	if rows.is_empty():
		return "[color=%s]No recipe matches.[/color]" % GREY
	var parts: PackedStringArray = ["[color=%s]%d recipes[/color]" % [GREY, rows.size()]]
	for r in rows:
		var where := Journal.station_name(r.station)
		if int(r.level) > 1:
			where += " level %d" % r.level
		var lock := "  [color=%s](milestone %d)[/color]" % [RED, r.tier] if r.locked else ""
		parts.append("[b]%s[/b]%s  [color=%s]@ %s[/color]\n    %s" % [r.name, lock, GREY, where, r.in])
	return "\n".join(parts)


static func worlds_text(here: String, planets: Dictionary, stats: Dictionary) -> String:
	var parts: PackedStringArray = ["[color=%s][b]WORLDS[/b][/color]\n" % GOLD]
	for w in Journal.worlds(here, planets, stats):
		var tag := "  [color=%s](you are here)[/color]" % GREEN if w.body == here else ""
		parts.append("[b]%s[/b]%s\n    Stage: %s · %.1f h spent here" % [w.name, tag, w.stage, w.hours])
	var unseen := SolarSystem.BODIES.size() - planets.size()
	if unseen > 0:
		parts.append("\n[color=%s]%d more bodies in the system you haven't set foot on.[/color]" % [GREY, unseen])
	return "\n".join(parts)


static func stats_text(stats: Dictionary) -> String:
	var parts: PackedStringArray = ["[color=%s][b]STATS[/b][/color]\n" % GOLD]
	for s: Array in Journal.STATS:
		parts.append("%s: [b]%s[/b]" % [s[1], Journal.shown(s[0], stats)])
	var mined: PackedStringArray = []
	for k: String in stats:
		if k.begins_with("mined:"):
			mined.append("%s %d" % [k.trim_prefix("mined:").replace("_", " "), int(stats[k])])
	if not mined.is_empty():
		parts.append("\n[color=%s]Deposits by kind:[/color] %s" % [GREY, ", ".join(mined)])
	var n := Journal.bestiary_count(stats)
	parts.append("[color=%s]Bestiary:[/color] %d of %d kinds met" % [GREY, n.x, n.y])
	return "\n".join(parts)


## The Close calls page (v13 Z2): the closest the suit's air has come to running out on the way back.
static func calls_text(stats: Dictionary) -> String:
	var parts: PackedStringArray = ["[color=%s][b]CLOSEST CALLS[/b][/color]\n" % GOLD]
	var kept := Journal.calls(stats)
	if kept.is_empty():
		parts.append("[color=%s]None yet. Come back with under %d %% of your air and it's written here.[/color]" % [GREY, roundi(Journal.CLOSE_SHARE * 100.0)])
	for c: Dictionary in kept:
		var world: String = SolarSystem.BODIES[c.body].name if SolarSystem.BODIES.has(c.body) else c.body
		parts.append("[b]%s[/b]  [color=%s]%s, %d m out[/color]" % [Journal.call_line(c.air), GREY, world, roundi(c.far)])
	return "\n".join(parts)


## The Achievements page: earned marks first (in the colour of their kind, with their glyph), then the
## rest dimmed with how to earn them.
static func achievements_text(earned: PackedStringArray) -> String:
	var parts: PackedStringArray = ["[color=%s][b]ACHIEVEMENTS[/b][/color]  [color=%s]%d of %d[/color]\n" % [GOLD, GREY, earned.size(), Achievements.DEFS.size()]]
	for id in earned:
		if not Achievements.known(id):
			continue
		var d: Dictionary = Achievements.DEFS[id]
		var c: Color = Achievements.COLORS.get(d.kind, Color.WHITE)
		parts.append("[color=#%s]%s[/color] [b]%s[/b]  [color=%s]%s[/color]" % [c.to_html(false), d.icon, d.title, GREY, d.text])
	var left: PackedStringArray = []
	for id: String in Achievements.DEFS:
		if not earned.has(id):
			var d: Dictionary = Achievements.DEFS[id]
			left.append("[color=%s]○ %s · %s[/color]" % [GREY, d.title, d.text])
	if not left.is_empty():
		parts.append("\n[color=%s][b]Still to earn[/b][/color]" % GOLD)
		parts.append_array(left)
	return "\n".join(parts)
