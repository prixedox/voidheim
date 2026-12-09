## The world map (M): the land as seen from above, drawn from the terrain itself, dark where you haven't
## been; you, other players, your bases, pads, caches and found altars marked on it.
class_name WorldMap
extends CanvasLayer

const PIXELS := 256
## The map shows this much of the world across (metres).
const SPAN := Explore.CELL * Explore.SIDE
## The survey grid's and the scale bar's step (metres).
const GRID := 200.0

var _land := TextureRect.new()
var _fog := TextureRect.new()
var _marks := Control.new()
var _markers: Array[Dictionary] = []
var _task := -1
var _image: Image
## v13 X1: the land's colour-is-air shader, and the share of the world in colour as the map writes it.
var _colour := ShaderMaterial.new()
var share_text := ""


func _ready() -> void:
	visible = false
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.75)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	for r: TextureRect in [_land, _fog]:
		r.anchor_left = 0.5
		r.anchor_right = 0.5
		r.anchor_top = 0.5
		r.anchor_bottom = 0.5
		r.offset_left = -320
		r.offset_right = 320
		r.offset_top = -320
		r.offset_bottom = 320
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(r)
	_colour.shader = preload("res://game/ui/world_map_colour.gdshader")
	_colour.set_shader_parameter("dead_colour", Breath.DEAD_COLOUR)
	_land.material = _colour
	_marks.anchor_left = 0.5
	_marks.anchor_right = 0.5
	_marks.anchor_top = 0.5
	_marks.anchor_bottom = 0.5
	_marks.offset_left = -320
	_marks.offset_right = 320
	_marks.offset_top = -320
	_marks.offset_bottom = 320
	_marks.draw.connect(_draw_marks)
	add_child(_marks)


## Start drawing the land on a worker thread (it takes a moment); the map shows it once done.
func build(gen: TerrainGen, palette: Color, water_level: float) -> void:
	_task = WorkerThreadPool.add_task(_render.bind(gen, palette, water_level))


func _render(gen: TerrainGen, palette: Color, water_level: float) -> void:
	var img := Image.create(PIXELS, PIXELS, false, Image.FORMAT_RGB8)
	var step := SPAN / PIXELS
	for py in PIXELS:
		for px in PIXELS:
			var x := (px + 0.5) * step - SPAN * 0.5
			var z := (py + 0.5) * step - SPAN * 0.5
			if Vector2(x, z).length() > TerrainGen.RADIUS:
				img.set_pixel(px, py, Color(0.06, 0.05, 0.08))
				continue
			var h := gen.height(x, z)
			var tint: Color = TerrainField.REGION_TINT[gen.region(x, z)] * palette
			# Light from the north-west, so hills stand out.
			var shade := clampf(1.0 + (h - gen.height(x - step, z - step)) * 0.08, 0.6, 1.3)
			var c := tint * shade * (0.75 + clampf(h / 120.0, -0.3, 0.4))
			if h < water_level:
				c = Color(0.14, 0.32, 0.45)
			img.set_pixel(px, py, Color(c.r, c.g, c.b))
	_image = img


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


## `spots` are the air spots (x, z, reach; see Breath) the land is in colour round, `world` terraforming's
## colour everywhere (Breath.world_colour).
func open(grid: PackedByteArray, markers: Array[Dictionary], spots: Array[Vector3] = [], world: float = 0.0) -> void:
	var packed: Array[Vector4] = []
	for s: Vector3 in spots.slice(0, Breath.MAX_SPOTS):
		var r := maxf(s.z / SPAN, Breath.MAP_SPOT_MIN_PX / 640.0)
		packed.append(Vector4(s.x / SPAN + 0.5, s.y / SPAN + 0.5, r, 0.0))
	while packed.size() < Breath.MAX_SPOTS:
		packed.append(Vector4.ZERO)
	_colour.set_shader_parameter("spots", packed)
	_colour.set_shader_parameter("spot_count", mini(spots.size(), Breath.MAX_SPOTS))
	_colour.set_shader_parameter("world", world)
	share_text = Breath.share_text(Breath.colour_share(spots, world, TerrainGen.RADIUS))
	if _image != null and _land.texture == null:
		_land.texture = ImageTexture.create_from_image(_image)
	var fog := Image.create(Explore.SIDE, Explore.SIDE, false, Image.FORMAT_RGBA8)
	for j in Explore.SIDE:
		for i in Explore.SIDE:
			fog.set_pixel(i, j, Color(0, 0, 0, 0.0 if grid[j * Explore.SIDE + i] == 1 else 0.92))
	_fog.texture = ImageTexture.create_from_image(fog)
	_markers = markers
	_marks.queue_redraw()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## The labels' font size, and where they were last written (label_places).
const LABEL_SIZE := 14
var placed := []


## Markers: {at: Vector2 (x, z), color, label, size}.
func _draw_marks() -> void:
	var scale := 640.0 / SPAN
	var font := ThemeDB.fallback_font
	# A survey grid every GRID metres, faint, and the suit's trim round the edge with corner ticks.
	var lines := Color(1, 1, 1, 0.07)
	var g := GRID * scale
	var n := int(320.0 / g)
	for i in range(-n, n + 1):
		_marks.draw_line(Vector2(320 + i * g, 0), Vector2(320 + i * g, 640), lines, 1.0)
		_marks.draw_line(Vector2(0, 320 + i * g), Vector2(640, 320 + i * g), lines, 1.0)
	_marks.draw_rect(Rect2(0, 0, 640, 640), Color(SuitTheme.TRIM, 0.6), false, 2.0)
	for c: Vector2 in [Vector2(0, 0), Vector2(640, 0), Vector2(0, 640), Vector2(640, 640)]:
		var d := Vector2(signf(320 - c.x), signf(320 - c.y)) * 18.0
		_marks.draw_line(c, c + Vector2(d.x, 0), SuitTheme.TRIM, 4.0)
		_marks.draw_line(c, c + Vector2(0, d.y), SuitTheme.TRIM, 4.0)
	# North, and a scale bar of GRID metres.
	_marks.draw_colored_polygon(PackedVector2Array([Vector2(320, -22), Vector2(312, -8), Vector2(328, -8)]), SuitTheme.TRIM)
	_marks.draw_string(font, Vector2(306, -26), "N", HORIZONTAL_ALIGNMENT_CENTER, 28, 16, SuitTheme.TRIM)
	_marks.draw_line(Vector2(0, 656), Vector2(g, 656), Color.WHITE, 2.0)
	_marks.draw_line(Vector2(0, 650), Vector2(0, 662), Color.WHITE, 2.0)
	_marks.draw_line(Vector2(g, 650), Vector2(g, 662), Color.WHITE, 2.0)
	_marks.draw_string(font, Vector2(g + 8, 661), "%d m" % int(GRID), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	_marks.draw_string(font, Vector2(400, 661), "M to close", HORIZONTAL_ALIGNMENT_RIGHT, 240, 13, Color(1, 1, 1, 0.6))
	_marks.draw_string(font, Vector2(0, -12), share_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.45, 1.0, 0.82))
	placed = label_places(font)
	for i in _markers.size():
		var m := _markers[i]
		var p: Vector2 = (m.at as Vector2) * scale + Vector2(320, 320)
		var r := float(m.get("size", 5.0))
		# A dark ring under each mark, so it reads on any ground.
		_marks.draw_circle(p, r + 2.0, Color(0, 0, 0, 0.7))
		_marks.draw_circle(p, r, m.color)
	for i in _markers.size():
		if placed[i] != null:
			var m := _markers[i]
			_marks.draw_string_outline(font, placed[i], m.label, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, 4, Color(0, 0, 0, 0.85))
			_marks.draw_string(font, placed[i], m.label, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, m.color)


## v14 Z1: each marker's label start on the map (null where it is left off), apart from each other
## (MapLabels). The later markers matter more (you last, the "?" shapes first), so they are placed first.
func label_places(font: Font) -> Array:
	var scale := 640.0 / SPAN
	var anchors: Array[Vector2] = []
	var sizes: Array[Vector2] = []
	var order: Array[int] = []
	for i in _markers.size():
		var m := _markers[i]
		anchors.append((m.at as Vector2) * scale + Vector2(320, 320))
		var text := str(m.get("label", ""))
		sizes.append(Vector2.ZERO if text == "" else font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE))
		order.push_front(i)
	return MapLabels.place(anchors, sizes, order)
