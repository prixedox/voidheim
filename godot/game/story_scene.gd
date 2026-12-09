## The game's two set pieces, played over the world with a camera of their own and black bars:
## the opening (the pod coming down in flames onto the plain, the story's first lines under it) on a new
## world's first start, and the ending (the camera round the lit Beacon, the Holders' answer, the credits,
## then "keep playing" or back to the title) when the Beacon is lit. Esc or Enter skips. The pilot stands
## still meanwhile.
class_name StoryScene
extends CanvasLayer

signal done

const BAR := 0.11
## The opening: the pod falls from this high, over this many seconds, from this far out.
const FALL_HEIGHT := 260.0
const FALL_SECONDS := 6.0
const FALL_OUT := Vector3(-140, 0, 90)

var main: Main
var ending := false
var _camera := Camera3D.new()
## v14 N3: the scene's own camera shake (0 … 1, dying away), only with the camera shake setting on.
var shaking := 0.0
## How far the picture jolts at a full shake (m of the camera's offset), and how fast a shake dies.
const SHAKE_REACH := 0.35
const SHAKE_DECAY := 1.6
## Seconds of a first landing's arrival: the camera coming down over the landing site to the pilot.
const ARRIVAL_SECONDS := 7.0
var _caption := Label.new()
var _bars: Array[ColorRect] = []
var _skip := false
var _finished := false
## Set by --capture=opening / ending: hold the frame instead of running on.
var posed := false


static func play_opening(m: Main, hold := false) -> StoryScene:
	var s := StoryScene.new()
	s.main = m
	s.posed = hold
	m.add_child(s)
	s._opening()
	return s


## v14 N3: a first landing away from Outhold: the camera comes down out of the sky over the pilot, the world
## named and its survey note under it.
static func play_arrival(m: Main, hold := false) -> StoryScene:
	var s := StoryScene.new()
	s.main = m
	s.posed = hold
	m.add_child(s)
	s._arrival()
	return s


static func play_ending(m: Main, hold := false) -> StoryScene:
	var s := StoryScene.new()
	s.main = m
	s.ending = true
	s.posed = hold
	m.add_child(s)
	s._ending()
	return s


func _ready() -> void:
	layer = 20
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 1.0 - BAR
		bar.anchor_bottom = BAR if top else 1.0
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
		_bars.append(bar)
	_caption.anchor_left = 0.1
	_caption.anchor_right = 0.9
	_caption.anchor_top = 1.0 - BAR
	_caption.anchor_bottom = 1.0
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_override(&"font", SuitTheme.face(500, 2))
	_caption.add_theme_font_size_override(&"font_size", 22)
	_caption.add_theme_color_override(&"font_color", SuitTheme.TEXT)
	add_child(_caption)
	main.add_child(_camera)
	_camera.fov = 55.0
	_camera.far = 6000.0
	_camera.current = true
	main.player.set_physics_process(false)
	main.player.set_process_unhandled_input(false)
	main.hud.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if posed:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_skip = true


## Show `text` under the picture, faded in, for `seconds` (cut short by a skip).
func _say(text: String, seconds: float) -> void:
	_caption.text = text
	_caption.modulate.a = 0.0
	create_tween().tween_property(_caption, "modulate:a", 1.0, 0.6)
	var t := 0.0
	while t < seconds and not _skip:
		await get_tree().process_frame
		t += get_process_delta_time()


func _opening() -> void:
	var land: Vector3 = main.pod.global_position
	main.pod.visible = false
	var falling := Pod.new()
	main.add_child(falling)
	var from := land + FALL_OUT + Vector3(0, FALL_HEIGHT, 0)
	falling.global_position = from
	# v14 Y1: its own re-entry, a hot glow on its leading side and a smoke trail, cooling as it comes down.
	var burning := Effects.reentry()
	falling.add_child(burning)
	# The camera stands off the landing site, low, to the side of the pod's path (v14 Y1), so its smoke trail
	# draws out across the sky rather than hiding behind it.
	var eye := land + Vector3(34, 0, 46)
	eye.y = main.terrain_gen.height(eye.x, eye.z) + 4.0
	_camera.global_position = eye
	var lines := Story.opening_lines()
	var fall := create_tween()
	fall.tween_method(func(f: float) -> void:
		var at := from.lerp(land, f)
		at.y = lerpf(from.y, land.y, f * f)
		falling.global_position = at
		var ahead := land - at
		if ahead.length() > 0.5:
			Effects.aim_reentry(burning, ahead)
		Effects.reentry_heat(burning, Story.reentry_heat(f))
		_camera.look_at(at.lerp(land, 0.3) + Vector3(0, 2, 0), Vector3.UP), 0.0, 1.0, FALL_SECONDS).set_ease(Tween.EASE_IN)
	if posed:
		# Fallen for real to most of the way down, so the smoke trail is strung out behind it (Shots.SETTLE).
		_caption.text = lines[1]
		await get_tree().create_timer(FALL_SECONDS * 0.7).timeout
		fall.pause()
		return
	await _say(lines[0], hold(lines[0]))
	if not _skip:
		await _say(lines[1], maxf(0.0, FALL_SECONDS - hold(lines[0])))
	fall.kill()
	# The smoke it left hangs on over the plain after it is down, then thins away.
	var smoke := burning.get_node("Smoke") as CPUParticles3D
	smoke.reparent(main)
	smoke.emitting = false
	get_tree().create_timer(smoke.lifetime).timeout.connect(smoke.queue_free)
	falling.queue_free()
	main.pod.visible = true
	if not _skip:
		# Down: a flash, a burst of rock and dust, the ground shakes.
		Effects.flash(main, land + Vector3(0, 1, 0), Color(1.0, 0.7, 0.4))
		Effects.burst(main, land + Vector3(0, 0.5, 0), Color(0.5, 0.45, 0.4), 60)
		Effects.dust(main, land + Vector3(0, 0.3, 0), Color(0.62, 0.52, 0.42), 6.0)
		main.audio.play("impact", land, 8.0)
		main.audio.play("break_rock", land, 4.0)
		shake(0.8)
		var settle := create_tween()
		settle.tween_property(_camera, "global_position", land + Vector3(9, 3.0, -7), 3.0).set_trans(Tween.TRANS_SINE)
		settle.parallel().tween_method(func(_f: float) -> void: _camera.look_at(land + Vector3(0, 1, 0), Vector3.UP), 0.0, 1.0, 3.0)
		for i in range(2, lines.size()):
			if _skip:
				break
			await _say(lines[i], hold(lines[i]))
		settle.kill()
	_finish()


func _arrival() -> void:
	var at: Vector3 = main.player.global_position
	var lines := Story.arrival_lines(main.save.body)
	var high := at + Vector3(60, 140, -60)
	var low := at + Vector3(6, 3.0, 6)
	low.y = maxf(low.y, main.terrain_gen.height(low.x, low.z) + 2.0)
	_camera.global_position = high
	_camera.look_at(at, Vector3.UP)
	var down := create_tween()
	down.tween_method(func(f: float) -> void:
		_camera.global_position = high.lerp(low, f)
		_camera.look_at(at + Vector3(0, 1.2, 0), Vector3.UP), 0.0, 1.0, ARRIVAL_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if posed:
		down.pause()
		down.custom_step(ARRIVAL_SECONDS * 0.6)
		_caption.text = lines[0]
		return
	for line in lines:
		if _skip:
			break
		await _say(line, maxf(hold(line), ARRIVAL_SECONDS / lines.size()))
	down.kill()
	_finish()


## A jolt of the scene's camera by `amount` (0 … 1); none with camera shake off in settings.
func shake(amount: float) -> void:
	if main.player.shake_on:
		shaking = maxf(shaking, clampf(amount, 0.0, 1.0))


func _process(delta: float) -> void:
	shaking = move_toward(shaking, 0.0, delta * SHAKE_DECAY)
	_camera.h_offset = randf_range(-1.0, 1.0) * SHAKE_REACH * shaking
	_camera.v_offset = randf_range(-1.0, 1.0) * SHAKE_REACH * shaking


## Seconds to hold a caption (Credits.hold).
static func hold(text: String) -> float:
	return Credits.hold(text)


func _ending() -> void:
	var at := _beacon_spot()
	var lines := Story.ending_lines(main.ending_variant())
	var orbit := create_tween().set_loops()
	orbit.tween_method(func(a: float) -> void:
		var eye := at + Vector3(cos(a) * 46.0, 0, sin(a) * 46.0)
		eye.y = maxf(main.terrain_gen.height(eye.x, eye.z) + 6.0, at.y + 10.0)
		_camera.global_position = eye
		_camera.look_at(at + Vector3(0, 30, 0), Vector3.UP), 0.0, TAU, 80.0)
	main.audio.play("chime", main.player.global_position + Vector3(0, 1.6, 0), 0.0)
	if posed:
		orbit.pause()
		orbit.custom_step(12.0)
		_caption.text = "THE BEACON IS LIT"
		return
	await _say("THE BEACON IS LIT", 3.5)
	# What the Beacon brings (Story.ENDINGS, by how far Outhold lived), a line at a time.
	for s: String in lines:
		if _skip:
			break
		await _say(s, hold(s))
	_skip = false
	_caption.text = ""
	var roll := CreditsRoll.new()
	add_child(roll)
	await roll.finished
	roll.queue_free()
	orbit.kill()
	_ask_after()


## "Keep playing" or back to the title, over the last view of the Beacon.
func _ask_after() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var keep := MenuItem.new("Keep playing", func() -> void: _finish())
	var title := MenuItem.new("Save and return to the title", func() -> void:
		main.write_save()
		main.to_title())
	box.add_child(keep)
	box.add_child(title)
	keep.grab_focus()


## The lit Beacon's foot, or the pilot when it can't be found.
func _beacon_spot() -> Vector3:
	for key: String in main.base.pieces:
		if main.base.pieces[key].kind == "beacon":
			var node: Node3D = main.base.get("_nodes").get(key)
			if node != null:
				return node.global_position
	return main.player.global_position


## v14 S1: end a scene a capture batch posed and held, giving the world back to the next shot (it hung
## over every shot after it); nothing that waits for the scene's end is told.
func drop() -> void:
	_finish(false)


func _finish(tell := true) -> void:
	if _finished:
		return
	_finished = true
	main.player.camera.current = true
	main.player.set_physics_process(true)
	main.player.set_process_unhandled_input(true)
	main.hud.visible = true
	if not _capturing():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_camera.queue_free()
	if tell:
		done.emit()
	queue_free()


## Whether a capture run is on (the Capture autoload), looked up at run time so this script also loads
## where autoloads don't (unit tests).
static func _capturing() -> bool:
	var root := (Engine.get_main_loop() as SceneTree).root if Engine.get_main_loop() is SceneTree else null
	var c := root.get_node_or_null("Capture") if root else null
	return c != null and bool(c.call("active"))
