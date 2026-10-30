## The world map (M): the land as seen from above, drawn from the terrain itself, dark where you haven't
## been; you, other players, your bases, pads, caches and found altars marked on it.
class_name WorldMap
extends CanvasLayer

const PIXELS := 256
## The map shows this much of the world across (metres).
const SPAN := Explore.CELL * Explore.SIDE

var _land := TextureRect.new()
var _fog := TextureRect.new()
var _marks := Control.new()
var _markers: Array[Dictionary] = []
var _task := -1
var _image: Image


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


func open(grid: PackedByteArray, markers: Array[Dictionary]) -> void:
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


## Markers: {at: Vector2 (x, z), color, label, size}.
func _draw_marks() -> void:
	var scale := 640.0 / SPAN
	for m in _markers:
		var p: Vector2 = (m.at as Vector2) * scale + Vector2(320, 320)
		_marks.draw_circle(p, float(m.get("size", 5.0)), m.color)
		if m.get("label", "") != "":
			_marks.draw_string(ThemeDB.fallback_font, p + Vector2(8, 5), m.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, m.color)
