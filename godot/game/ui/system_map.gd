## The system map (M, once you're high enough in a ship): the star's bodies, what each is and holds (its
## boss and signature places), and what a trip there costs from here. Picking one asks the world to make the trip.
class_name SystemMap
extends CanvasLayer

signal travel_requested(body: String)

var _list := VBoxContainer.new()


func _ready() -> void:
	visible = false
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -380
	panel.offset_right = 380
	panel.offset_top = -320
	panel.offset_bottom = 320
	panel.add_theme_stylebox_override("panel", SuitTheme.panel(SuitTheme.INK_SOLID))
	add_child(panel)
	# v14 PT15: each world's suit danger made the list taller than the screen: it scrolls in the panel.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_list.add_theme_constant_override("separation", 10)


func open(here: String, fuel: float) -> void:
	for c in _list.get_children():
		c.queue_free()
	var head := Label.new()
	head.text = "SYSTEM MAP — you are at %s · hydrogen aboard %d" % [SolarSystem.BODIES[here].name, int(fuel)]
	head.add_theme_font_size_override("font_size", 20)
	head.add_theme_color_override("font_color", SuitTheme.TRIM)
	_list.add_child(head)
	for id: String in SolarSystem.BODIES:
		var b: Dictionary = SolarSystem.BODIES[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var go := Button.new()
		go.custom_minimum_size.x = 150
		go.text = b.name
		# The station is a round trip from here: dock, trade, come back to where you were.
		var cost := SolarSystem.trip_fuel(here, id) * (2.0 if id == "ring_station" else 1.0)
		go.disabled = id == here or cost > fuel
		go.pressed.connect(func() -> void: travel_requested.emit(id))
		row.add_child(go)
		var info := Label.new()
		info.custom_minimum_size.x = 540
		info.autowrap_mode = TextServer.AUTOWRAP_WORD
		var why := "you are here" if id == here else "dock & trade, %d hydrogen there and back" % int(cost) if not b.landable else "%d hydrogen, %d min" % [int(cost), int(SolarSystem.trip_seconds(here, id) / 60.0)]
		var more := SolarSystem.highlights(id)
		info.text = "%s  (%s)%s" % [b.blurb, why, "" if more == "" else "\n" + more]
		row.add_child(info)
		_list.add_child(row)
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
