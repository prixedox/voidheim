## A small drawn icon for an item, so the pack and the recipes read at a glance without art for 170 items:
## its shape says what kind of thing it is (gear a blade, food a round, ore a rough lump, a bar an ingot, a
## part a plate, a kit a crate), its colour is the kind's, shifted a little per item so neighbours differ.
class_name ItemIcon
extends Control

var id := ""
## The count in the corner; 0 hides it.
var count := 0


static func make(item: String, n := 0, px := 26.0) -> ItemIcon:
	var icon := ItemIcon.new()
	icon.id = item
	icon.count = n
	icon.custom_minimum_size = Vector2(px, px)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_PASS
	icon.tooltip_text = ItemIcon.describe(item)
	return icon


## What kind of thing `item` is, from the tables that know it.
static func kind_of(item: String) -> String:
	if Gear.DEFS.has(item):
		return "gear"
	if Food.DEFS.has(item):
		return "food"
	if Stims.DEFS.has(item):
		return "stim"
	if Modules.DEFS.has(item):
		return "module"
	if Station.KINDS.has(item) or item.ends_with("_kit"):
		return "kit"
	if item.ends_with("_ore") or item in ["stone", "ice", "silica", "sulphur", "meteor_iron", "frost_crystal", "deuterium", "scrap_metal"]:
		return "ore"
	match Items.belt_shape(item):
		"ingot":
			return "bar"
		"plate":
			return "part"
	return "other"


const KIND_COLORS := {
	"gear": Color(0.95, 0.72, 0.3),
	"food": Color(0.55, 0.85, 0.4),
	"stim": Color(0.4, 0.85, 0.9),
	"module": Color(0.75, 0.55, 0.95),
	"kit": Color(0.9, 0.55, 0.3),
	"ore": Color(0.62, 0.56, 0.5),
	"bar": Color(0.78, 0.8, 0.85),
	"part": Color(0.5, 0.7, 0.95),
	"other": Color(0.8, 0.75, 0.65),
}


static var _pictures := {}


## The rendered picture for items of `kind` (godot/art/icons/<kind>.png), or null where there is none.
static func picture(kind: String) -> Texture2D:
	if not _pictures.has(kind):
		var path := "res://art/icons/%s.png" % kind
		_pictures[kind] = load(path) if ResourceLoader.exists(path) else null
	return _pictures[kind]


## The icon's colour: its kind's, turned a little by the item's name.
static func color_of(item: String) -> Color:
	var base: Color = KIND_COLORS[kind_of(item)]
	var h := float(hash(item) % 1000) / 1000.0
	return Color.from_hsv(fposmod(base.h + (h - 0.5) * 0.12, 1.0), clampf(base.s + (h - 0.5) * 0.2, 0.0, 1.0), base.v)


## A tooltip: name, kind and weight, and for gear its tier and what it does.
static func describe(item: String) -> String:
	if not Items.exists(item):
		return item
	var lines := PackedStringArray(["%s" % Items.display_name(item), "%s · %.1f kg" % [kind_of(item).capitalize(), Items.weight(item)]])
	if Gear.DEFS.has(item):
		var g: Dictionary = Gear.DEFS[item]
		var stat := ""
		for k: String in ["damage", "armor", "block", "insulation"]:
			if g.has(k):
				stat += "  %s %s" % [k, str(g[k])]
		lines.append("Tier %d %s%s" % [g.tier, g.slot, stat])
	return "\n".join(lines)


func _draw() -> void:
	if id == "":
		return
	var s := size
	var c := ItemIcon.color_of(id)
	var dark := c.darkened(0.45)
	draw_rect(Rect2(Vector2.ZERO, s), Color(SuitTheme.INK, 0.85))
	draw_rect(Rect2(Vector2.ZERO, s), Color(c, 0.35), false, 1.0)
	# v13 Y1: the kind's rendered model (tools/blender/item_icons.py), pale grey tinted the item's colour;
	# the drawn shapes stand in where there is no render.
	var picture := ItemIcon.picture(ItemIcon.kind_of(id))
	if picture != null:
		var pad := s * 0.06
		draw_texture_rect(picture, Rect2(pad, s - pad * 2.0), false, c.lightened(0.2))
	else:
		_draw_shape(s, c, dark)
	_draw_count(s)


func _draw_shape(s: Vector2, c: Color, dark: Color) -> void:
	var m := s * 0.5
	var r := minf(s.x, s.y) * 0.32
	match ItemIcon.kind_of(id):
		"gear":
			draw_colored_polygon(PackedVector2Array([m + Vector2(-r, r), m + Vector2(r * 0.6, -r), m + Vector2(r, -r * 0.6), m + Vector2(-r * 0.6, r * 1.0)]), c)
			draw_line(m + Vector2(-r, r), m + Vector2(-r * 0.4, r * 0.4), dark, 3.0)
		"food":
			draw_circle(m, r, c)
			draw_circle(m + Vector2(-r * 0.3, -r * 0.3), r * 0.3, c.lightened(0.35))
		"stim":
			draw_rect(Rect2(m + Vector2(-r * 0.45, -r * 0.6), Vector2(r * 0.9, r * 1.6)), c)
			draw_rect(Rect2(m + Vector2(-r * 0.25, -r), Vector2(r * 0.5, r * 0.45)), dark)
		"module":
			draw_colored_polygon(PackedVector2Array([m + Vector2(0, -r), m + Vector2(r, 0), m + Vector2(0, r), m + Vector2(-r, 0)]), c)
			draw_circle(m, r * 0.35, dark)
		"kit":
			draw_rect(Rect2(m - Vector2(r, r * 0.8), Vector2(r * 2, r * 1.6)), c)
			draw_line(m + Vector2(-r, 0), m + Vector2(r, 0), dark, 2.0)
			draw_line(m + Vector2(0, -r * 0.8), m + Vector2(0, r * 0.8), dark, 2.0)
		"ore":
			var pts := PackedVector2Array()
			for i in 7:
				var a := TAU * i / 7.0
				var k := 0.75 + 0.25 * float((hash(id) >> i) & 3) / 3.0
				pts.append(m + Vector2(cos(a), sin(a)) * r * k)
			draw_colored_polygon(pts, c)
		"bar":
			draw_colored_polygon(PackedVector2Array([m + Vector2(-r, r * 0.4), m + Vector2(-r * 0.6, -r * 0.4), m + Vector2(r * 0.6, -r * 0.4), m + Vector2(r, r * 0.4)]), c)
			draw_line(m + Vector2(-r * 0.6, -r * 0.4), m + Vector2(r * 0.6, -r * 0.4), c.lightened(0.4), 2.0)
		"part":
			draw_rect(Rect2(m - Vector2(r, r * 0.7), Vector2(r * 2, r * 1.4)), c)
			for i in 3:
				draw_circle(m + Vector2(-r * 0.6 + i * r * 0.6, 0), r * 0.14, dark)
		_:
			draw_circle(m, r * 0.8, c)


func _draw_count(s: Vector2) -> void:
	if count > 0:
		var font := get_theme_default_font()
		var t := str(count) if count < 1000 else "%dk" % (count / 1000)
		draw_string_outline(font, Vector2(1, s.y - 2), t, HORIZONTAL_ALIGNMENT_RIGHT, s.x - 3, 11, 4, Color.BLACK)
		draw_string(font, Vector2(1, s.y - 2), t, HORIZONTAL_ALIGNMENT_RIGHT, s.x - 3, 11, Color.WHITE)
