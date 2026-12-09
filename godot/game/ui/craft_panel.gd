## The inventory and crafting panel (Tab): what you carry on the left, recipes on the right. A recipe
## shows what it takes and where; its button works only when it can be made here and now.
class_name CraftPanel
extends CanvasLayer

signal craft_requested(recipe: String)
signal place_requested(kit: String)
signal repair_requested(item: String)
signal upgrade_requested(item: String)
signal drink_requested(item: String)
signal fit_requested(item: String)

var _inventory_list := VBoxContainer.new()
var _recipe_list := VBoxContainer.new()
var _root := PanelContainer.new()
## Milestone tiers done (set by main before each refresh): recipes a later tier opens show locked.
var milestone := 0
## v14 N1: the difficulty played's cost scale (Main.tune().costs, Hardship.scale_cost): every cost shown
## and every can-afford test here is what the game will really take.
var cost_scale := 1.0
## The recipe list's filter: text the output's name must hold, and whether only what can be made now shows.
var _filter := LineEdit.new()
var _ready_only := CheckBox.new()
var _weight := Label.new()
## The last refresh's arguments, so the filter can redraw the list without main.
var _last: Array = []


func _ready() -> void:
	visible = false
	_root.anchor_left = 0.5
	_root.anchor_right = 0.5
	_root.anchor_top = 0.5
	_root.anchor_bottom = 0.5
	_root.offset_left = -460
	_root.offset_right = 460
	_root.offset_top = -280
	_root.offset_bottom = 280
	_root.add_theme_stylebox_override("panel", SuitTheme.panel(SuitTheme.INK_SOLID))
	add_child(_root)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	_root.add_child(columns)
	columns.add_child(_column("Carrying", _inventory_list, 300))
	columns.add_child(_column("Make", _recipe_list, 560))
	# Over the recipes: a search box and "only what I can make here".
	var make_col := columns.get_child(1) as VBoxContainer
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	_filter.placeholder_text = "Search recipes"
	_filter.custom_minimum_size.x = 300
	_filter.text_changed.connect(func(_t: String) -> void: _redraw())
	bar.add_child(_filter)
	_ready_only.text = "Ready to make"
	_ready_only.toggled.connect(func(_on: bool) -> void: _redraw())
	bar.add_child(_ready_only)
	make_col.add_child(bar)
	make_col.move_child(bar, 1)
	var carry_col := columns.get_child(0) as VBoxContainer
	_weight.add_theme_color_override("font_color", SuitTheme.DIM)
	carry_col.add_child(_weight)
	carry_col.move_child(_weight, 1)


func toggle() -> void:
	visible = not visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED


## `inv` is the pack; `stock` is the pack and the chests in reach together, which recipes can draw on.
## `condition` is how worn the drills and weapons are (see Gear.condition).
func refresh(inv: Dictionary, stock: Dictionary, stations_near: Array, equipped: Array, condition: Dictionary, levels: Dictionary = {}) -> void:
	_last = [inv, stock, stations_near, equipped, condition, levels]
	_redraw()


func _redraw() -> void:
	if _last.is_empty():
		return
	var inv: Dictionary = _last[0]
	var stock: Dictionary = _last[1]
	var stations_near: Array = _last[2]
	var equipped: Array = _last[3]
	var condition: Dictionary = _last[4]
	var levels: Dictionary = _last[5]
	for c in _inventory_list.get_children():
		c.queue_free()
	for c in _recipe_list.get_children():
		c.queue_free()
	var ids := inv.keys()
	ids.sort()
	if ids.is_empty():
		_inventory_list.add_child(_label("Nothing yet. Mine boulders and deposits (left mouse).", Color(0.7, 0.7, 0.7)))
	var carried := 0.0
	for id: String in ids:
		carried += Items.weight(id) * int(inv[id])
	_weight.text = "%d kg carried" % roundi(carried)
	# Plain goods sit in a grid of slots (hover for the name); what has a button keeps a row of its own.
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	var plain := ids.filter(func(id: String) -> bool: return not _has_actions(id))
	for id: String in plain:
		grid.add_child(ItemIcon.make(id, int(inv[id]), 38.0))
	if not plain.is_empty():
		_inventory_list.add_child(grid)
	for id: String in ids:
		if not _has_actions(id):
			continue
		# v14 Z2: the name on a line of its own, whole (wrapping if it must), and under it the condition,
		# level and buttons, which used to squeeze it down to "1 × Han…" beside them.
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 6)
		var tag := " (in use)" if equipped.has(id) else ""
		head.add_child(ItemIcon.make(id, 0, 24.0))
		var name_label := _label("%d × %s%s" % [inv[id], Items.display_name(id), tag], Color.WHITE)
		name_label.name = "GearName"
		name_label.tooltip_text = ItemIcon.describe(id)
		name_label.mouse_filter = Control.MOUSE_FILTER_PASS
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head.add_child(name_label)
		_inventory_list.add_child(head)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		# Under the name, past the icon.
		var indent := Control.new()
		indent.custom_minimum_size.x = 24.0
		row.add_child(indent)
		if Gear.wears(id):
			_add_condition(row, id, Gear.condition(condition, id), Inventory.can_afford(stock, Hardship.scale_cost(Gear.repair_cost(id), cost_scale)) and stations_near.has(Gear.REPAIR_STATION))
		if Gear.is_gear(id):
			_add_level(row, id, Gear.level(levels, id), stock, stations_near.has(Gear.UPGRADE_STATION))
		if Stims.DEFS.has(id):
			var sip := Button.new()
			sip.text = "Drink"
			sip.pressed.connect(func() -> void: drink_requested.emit(id))
			row.add_child(sip)
		if Modules.DEFS.has(id):
			var fit := Button.new()
			fit.text = "Take out" if equipped.has(id) else "Fit"
			fit.pressed.connect(func() -> void: fit_requested.emit(id))
			row.add_child(fit)
		if Station.KINDS.has(id):
			var place := Button.new()
			place.text = "Place"
			place.pressed.connect(func() -> void: place_requested.emit(id))
			row.add_child(place)
		_inventory_list.add_child(row)
	var stored := 0
	for id: String in stock:
		stored += int(stock[id]) - Inventory.count(inv, id)
	if stored > 0:
		_inventory_list.add_child(_label("+ %d in chests nearby" % stored, Color(0.6, 0.8, 0.95)))
	var query := _filter.text.strip_edges().to_lower()
	var ready_rows: Array[Control] = []
	var other_rows: Array[Control] = []
	for id: String in Recipes.DEFS:
		var r: Dictionary = Recipes.DEFS[id]
		var out_id: String = r.out.keys()[0]
		if query != "" and not Items.display_name(out_id).to_lower().contains(query) and not id.contains(query):
			continue
		if _ready_only.button_pressed and (Milestones.recipe_tier_of(id) > milestone or not Recipes.can_make(id, stock, stations_near, cost_scale)):
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.add_child(ItemIcon.make(out_id, 0, 24.0))
		var button := Button.new()
		button.text = Items.display_name(r.out.keys()[0]) + ("" if int(r.out.values()[0]) == 1 else " ×%d" % r.out.values()[0])
		button.custom_minimum_size.x = 170
		var gate := Milestones.recipe_tier_of(id)
		var locked := gate > milestone
		button.disabled = locked or not Recipes.can_make(id, stock, stations_near, cost_scale)
		button.pressed.connect(func() -> void: craft_requested.emit(id))
		button.tooltip_text = ItemIcon.describe(out_id)
		row.add_child(button)
		var needs: PackedStringArray = []
		var takes := Hardship.scale_cost(r.in, cost_scale)
		for item: String in takes:
			needs.append("%d %s" % [takes[item], Items.display_name(item)])
		var lv := int(r.get("level", 1))
		var where := "" if r.station == "suit" else "  @ %s%s" % [r.station, " Lv%d" % lv if lv > 1 else ""]
		if locked:
			where += "  (opens at milestone %d)" % gate
		var have: bool = not locked and (r.station == "suit" or (stations_near.has(r.station) and Recipes.level(stations_near) >= lv))
		var needs_label := _label(", ".join(needs) + where, Color(0.85, 0.85, 0.85) if have else Color(0.55, 0.5, 0.45))
		# Long lists end in "…" rather than pushing the column wider; the whole of it shows on hover.
		needs_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		needs_label.clip_text = true
		needs_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		needs_label.custom_minimum_size.x = 60
		needs_label.tooltip_text = needs_label.text
		needs_label.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(needs_label)
		# What can be made here and now comes first.
		(ready_rows if not button.disabled else other_rows).append(row)
	for row: Control in ready_rows + other_rows:
		_recipe_list.add_child(row)


## Whether item `id` gets a row of its own in the pack: anything with a button (gear, stims, modules, kits).
static func _has_actions(id: String) -> bool:
	return Gear.wears(id) or Gear.is_gear(id) or Stims.DEFS.has(id) or Modules.DEFS.has(id) or Station.KINDS.has(id)


## The gear's level, and an Upgrade button saying what the next one costs and where.
func _add_level(row: HBoxContainer, id: String, at: int, stock: Dictionary, at_station: bool) -> void:
	row.add_child(_label("Lv %d" % at, Color(0.95, 0.75, 0.35) if at > 1 else Color(0.7, 0.7, 0.7)))
	if at >= Gear.MAX_LEVEL:
		return
	var cost := Hardship.scale_cost(Gear.upgrade_cost(id, at + 1), cost_scale)
	var parts: PackedStringArray = []
	for item: String in cost:
		parts.append("%d %s" % [cost[item], Items.display_name(item)])
	var up := Button.new()
	up.text = "Upgrade"
	up.tooltip_text = "Level %d: %s @ %s" % [at + 1, ", ".join(parts), Gear.UPGRADE_STATION]
	up.disabled = not (at_station and Inventory.can_afford(stock, cost))
	up.pressed.connect(func() -> void: upgrade_requested.emit(id))
	row.add_child(up)


## How sound a tool is, red once worn, and a Repair button saying what it costs and where.
func _add_condition(row: HBoxContainer, id: String, sound: float, can_repair: bool) -> void:
	row.add_child(_label("%d%%" % roundi(sound * 100.0), Color(0.95, 0.35, 0.3) if sound < Gear.WORN else Color(0.6, 0.85, 0.6)))
	if sound >= 1.0:
		return
	var cost: Dictionary = Hardship.scale_cost(Gear.repair_cost(id), cost_scale)
	var parts: PackedStringArray = []
	for item: String in cost:
		parts.append("%d %s" % [cost[item], Items.display_name(item)])
	var fix := Button.new()
	fix.text = "Repair"
	fix.tooltip_text = "%s @ %s" % [", ".join(parts), Gear.REPAIR_STATION]
	fix.disabled = not can_repair
	fix.pressed.connect(func() -> void: repair_requested.emit(id))
	row.add_child(fix)


func _column(title: String, list: VBoxContainer, width: float) -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = width
	var head := _label(title, SuitTheme.TRIM)
	head.add_theme_font_size_override("font_size", 20)
	box.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 480
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	box.add_child(scroll)
	return box


func _label(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	return l
