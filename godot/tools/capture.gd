## Screenshot capture for checks: run
## `godot -- --capture=<name>[,<name>…] [--capture-wait=<frames>] [--capture-gap=<frames>]
## [--capture-settle=<frames>]` (frames after the pose before the picture, for a world that needs time to
## grow into it, v13 Y3).
## Waits for the world to settle, saves captures/<name>.png per requested shot and quits. Waits count
## frames, which are game time only at 60 fps or with --fixed-fps 60 (tools/capture.sh, v14 W4). Does
## nothing unless asked, so it's safe as an autoload.
extends Node

## Scenes pose themselves per shot (camera, time of day) on this signal, before the frame is taken.
signal shot_requested(name: String)

var _shots: PackedStringArray = []
var _wait := 180
## Frames between shots.
var _gap := 30
var _settle := 0
var _busy := false


## Whether this run is a screenshot, play-check or benchmark run, which must never touch the player's save.
## Read from the command line itself: Main asks before this node is ready, and after the last shot.
func active() -> bool:
	return Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--capture=") or a.begins_with("--check=") or a.begins_with("--bench="))


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_shots = arg.trim_prefix("--capture=").split(",")
		elif arg.begins_with("--capture-wait="):
			_wait = int(arg.trim_prefix("--capture-wait="))
		elif arg.begins_with("--capture-gap="):
			_gap = int(arg.trim_prefix("--capture-gap="))
		elif arg.begins_with("--capture-settle="):
			_settle = int(arg.trim_prefix("--capture-settle="))
	set_process(not _shots.is_empty())


func _process(_delta: float) -> void:
	_wait -= 1
	if _wait > 0 or _busy:
		return
	_busy = true
	var shot := _shots[0]
	_shots.remove_at(0)
	shot_requested.emit(shot)
	for i in maxi(_settle, int(Shots.SETTLE.get(shot, 0))):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures"))
	var image := get_viewport().get_texture().get_image()
	image.save_png("res://captures/%s.png" % shot)
	print("captured %s at %d fps" % [shot, Engine.get_frames_per_second()])
	if Engine.get_frames_per_second() < 30 and not OS.get_cmdline_args().has("--fixed-fps"):
		print("capture: slow frames without --fixed-fps run several physics steps each, so this shot "
			+ "may be later than posed; use tools/capture.sh")
	if _shots.is_empty():
		set_process(false)
		get_tree().quit()
	else:
		_wait = _gap
	_busy = false
