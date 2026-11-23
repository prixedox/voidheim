## The house look for every screen: the pilot's suit display. Smoked dark glass with cut corners, a thin
## orange frontier trim, a condensed technical face (Oxanium, SIL OFL, art/fonts). Merged into Godot's
## default theme once (`install`), so the title, the HUD under its CanvasLayer, popups and every panel share
## it without setting their own colours. (A theme set on the root window stops at CanvasLayers.)
class_name SuitTheme
extends RefCounted

## Smoked glass behind panels; nearly opaque where text must read over a bright sky.
const INK := Color(0.035, 0.04, 0.05, 0.84)
const INK_SOLID := Color(0.05, 0.055, 0.065, 0.97)
## The frontier orange: trim, focus, anything live.
const TRIM := Color(1.0, 0.52, 0.16)
const TEXT := Color(0.93, 0.91, 0.87)
const DIM := Color(0.6, 0.63, 0.66)
## How far each panel's corners are cut (px).
const CUT := 12

static var _theme: Theme
static var _faces := {}
static var _installed := false


## Make the suit look the default for every control. Safe to call again.
static func install() -> void:
	if _installed:
		return
	_installed = true
	ThemeDB.get_default_theme().merge_with(theme())
	ThemeDB.get_default_theme().default_font = face(500)
	ThemeDB.get_default_theme().default_font_size = 17
	ThemeDB.fallback_font = face(500)
	ThemeDB.fallback_font_size = 17


## Whether `install` has run.
static func installed() -> bool:
	return _installed


## The theme, built on first use.
static func theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


## Oxanium at `weight` (200 … 800), spaced out by `spacing` px between letters for headings.
static func face(weight: int, spacing: int = 0) -> FontVariation:
	var key := "%d:%d" % [weight, spacing]
	if not _faces.has(key):
		var f := FontVariation.new()
		f.base_font = preload("res://art/fonts/Oxanium.ttf")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		f.spacing_glyph = spacing
		_faces[key] = f
	return _faces[key]


## A panel of smoked glass with its top-left and bottom-right corners cut and a trim bar down its left.
static func panel(fill: Color = INK, trim_width: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.corner_detail = 1
	s.corner_radius_top_left = CUT
	s.corner_radius_bottom_right = CUT
	s.border_width_left = trim_width
	s.border_color = TRIM
	s.content_margin_left = 16 + trim_width
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


static func _flat(fill: Color, left: int, edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.corner_detail = 1
	s.corner_radius_top_left = 8
	s.corner_radius_bottom_right = 8
	s.border_width_left = left
	s.border_color = edge
	s.content_margin_left = 14 + left
	s.content_margin_right = 14
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	return s


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font = face(500)
	t.default_font_size = 17
	for kind: StringName in [&"Label", &"Button", &"OptionButton", &"LineEdit", &"CheckBox", &"PopupMenu", &"RichTextLabel"]:
		t.set_color(&"font_color", kind, TEXT)
	t.set_color(&"font_outline_color", &"Label", Color(0, 0, 0, 0.85))
	t.set_stylebox(&"panel", &"PanelContainer", panel())
	t.set_stylebox(&"panel", &"Panel", panel())
	t.set_stylebox(&"panel", &"PopupMenu", panel(INK_SOLID, 2))
	for kind: StringName in [&"Button", &"OptionButton"]:
		t.set_stylebox(&"normal", kind, _flat(Color(1, 1, 1, 0.05), 2, Color(DIM, 0.5)))
		t.set_stylebox(&"hover", kind, _flat(Color(TRIM, 0.16), 4, TRIM))
		t.set_stylebox(&"pressed", kind, _flat(Color(TRIM, 0.34), 4, TRIM))
		t.set_stylebox(&"hover_pressed", kind, _flat(Color(TRIM, 0.34), 4, TRIM))
		t.set_stylebox(&"disabled", kind, _flat(Color(1, 1, 1, 0.02), 2, Color(DIM, 0.2)))
		var focus := _flat(Color(0, 0, 0, 0), 0, TRIM)
		focus.draw_center = false
		focus.set_border_width_all(1)
		t.set_stylebox(&"focus", kind, focus)
		t.set_color(&"font_hover_color", kind, Color.WHITE)
		t.set_color(&"font_pressed_color", kind, Color.WHITE)
		t.set_color(&"font_focus_color", kind, Color.WHITE)
		t.set_color(&"font_disabled_color", kind, Color(DIM, 0.5))
	var field := _flat(INK, 0, TRIM)
	field.border_width_bottom = 2
	field.border_color = Color(TRIM, 0.45)
	t.set_stylebox(&"normal", &"LineEdit", field)
	var field_focus := field.duplicate() as StyleBoxFlat
	field_focus.border_color = TRIM
	t.set_stylebox(&"focus", &"LineEdit", field_focus)
	t.set_color(&"font_placeholder_color", &"LineEdit", Color(DIM, 0.7))
	t.set_color(&"caret_color", &"LineEdit", TRIM)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(DIM, 0.35)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	t.set_stylebox(&"slider", &"HSlider", track)
	var filled := track.duplicate() as StyleBoxFlat
	filled.bg_color = TRIM
	t.set_stylebox(&"grabber_area", &"HSlider", filled)
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", filled)
	t.set_color(&"font_hover_color", &"PopupMenu", Color.WHITE)
	t.set_stylebox(&"hover", &"PopupMenu", _flat(Color(TRIM, 0.25), 3, TRIM))
	return t
