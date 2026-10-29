## The production panel (P): what the factory makes per minute, and the power it has to do it.
class_name ProductionPanel
extends CanvasLayer

var _text := Label.new()


func _ready() -> void:
	visible = false
	var panel := PanelContainer.new()
	panel.offset_left = 24
	panel.offset_top = 24
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.09, 0.88)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	panel.add_child(_text)


func show_rates(rates: Dictionary, supplied: float, demanded: float, stored: float, capacity: float) -> void:
	var lines: PackedStringArray = ["PRODUCTION (per minute)"]
	var ids := rates.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return float(rates[a]) > float(rates[b]))
	for id: String in ids:
		lines.append("  %-18s %6.1f" % [Items.display_name(id), float(rates[id])])
	if ids.is_empty():
		lines.append("  nothing yet — build miners, belts and machines")
	lines.append("")
	lines.append("POWER  %d kW made, %d kW used" % [int(supplied), int(demanded)])
	if capacity > 0.0:
		lines.append("  batteries %d / %d kJ" % [int(stored), int(capacity)])
	_text.text = "\n".join(lines)
