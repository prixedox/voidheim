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


func toggle() -> void:
	visible = not visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED


## `inv` is the pack; `stock` is the pack and the chests in reach together, which recipes can draw on.
## `condition` is how worn the drills and weapons are (see Gear.condition).
func refresh(inv: Dictionary, stock: Dictionary, stations_near: Array, equipped: Array, condition: Dictionary, levels: Dictionary = {}) -> void:
	for c in _inventory_list.get_children():
		c.queue_free()
	for c in _recipe_list.get_children():
		c.queue_free()
	var ids := inv.keys()
	ids.sort()
	if ids.is_empty():
		_inventory_list.add_child(_label("Nothing yet. Mine boulders and deposits (left mouse).", Color(0.7, 0.7, 0.7)))
	for id: String in ids:
		var row := HBoxContainer.new()
		var tag := " (in use)" if equipped.has(id) else ""
		row.add_child(_label("%d × %s%s" % [inv[id], Items.display_name(id), tag], Color.WHITE))
		if Gear.wears(id):
			_add_condition(row, id, Gear.condition(condition, id), Inventory.can_afford(stock, Gear.repair_cost(id)) and stations_near.has(Gear.REPAIR_STATION))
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
	for id: String in Recipes.DEFS:
		var r: Dictionary = Recipes.DEFS[id]
		var row := HBoxContainer.new()
		var button := Button.new()
		button.text = Items.display_name(r.out.keys()[0]) + ("" if int(r.out.values()[0]) == 1 else " ×%d" % r.out.values()[0])
		button.custom_minimum_size.x = 170
		var gate := Milestones.recipe_tier_of(id)
		var locked := gate > milestone
		button.disabled = locked or not Recipes.can_make(id, stock, stations_near)
		button.pressed.connect(func() -> void: craft_requested.emit(id))
		row.add_child(button)
		var needs: PackedStringArray = []
		for item: String in r.in:
			needs.append("%d %s" % [r.in[item], Items.display_name(item)])
		var lv := int(r.get("level", 1))
		var where := "" if r.station == "suit" else "  @ %s%s" % [r.station, " Lv%d" % lv if lv > 1 else ""]
		if locked:
			where += "  (opens at milestone %d)" % gate
		var have: bool = not locked and (r.station == "suit" or (stations_near.has(r.station) and Recipes.level(stations_near) >= lv))
		row.add_child(_label(", ".join(needs) + where, Color(0.85, 0.85, 0.85) if have else Color(0.55, 0.5, 0.45)))
		_recipe_list.add_child(row)


## The gear's level, and an Upgrade button saying what the next one costs and where.
func _add_level(row: HBoxContainer, id: String, at: int, stock: Dictionary, at_station: bool) -> void:
	row.add_child(_label("Lv %d" % at, Color(0.95, 0.75, 0.35) if at > 1 else Color(0.7, 0.7, 0.7)))
	if at >= Gear.MAX_LEVEL:
		return
	var cost := Gear.upgrade_cost(id, at + 1)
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
	var cost: Dictionary = Gear.repair_cost(id)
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
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	box.add_child(scroll)
	return box


func _label(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	return l
