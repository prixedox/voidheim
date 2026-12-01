## v12 T2: the frame-time overlay (F3): frames a second, frame and process times, the renderer's draw calls,
## objects and primitives, the tree's node count, point lights (lit / all), creatures and the graphics
## quality. Refreshed four times a second so reading it costs next to nothing.
class_name PerfOverlay
extends PanelContainer

var _label := Label.new()
var _clock := 0.0
## Supplies the game's own counts: {creatures, quality} (set by Main).
var counts: Callable = func() -> Dictionary: return {}


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(24, 84)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.6)
	box.set_content_margin_all(8)
	add_theme_stylebox_override("panel", box)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(0.75, 1.0, 0.8))
	add_child(_label)


func toggle() -> void:
	visible = not visible
	_clock = 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	_clock -= delta
	if _clock > 0.0:
		return
	_clock = 0.25
	var c: Dictionary = counts.call()
	var lights := PerfTuning.light_counts(get_tree().root)
	_label.text = "\n".join([
		"%d fps   %.1f ms frame" % [Engine.get_frames_per_second(), 1000.0 / maxf(Engine.get_frames_per_second(), 1.0)],
		"process %.1f ms   physics %.1f ms" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0],
		"draw calls %d   objects %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)],
		"primitives %dk   video %d MB" % [int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0), int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)],
		"nodes %d   lights %d / %d" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), lights.y, lights.x],
		"creatures %d   quality %s" % [int(c.get("creatures", 0)), c.get("quality", "?")],
	])
