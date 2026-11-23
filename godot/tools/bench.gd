## Frame-time benchmark in the real game: run windowed (never headless, it measures the GPU)
## `godot --path . -- --bench=landing,storm,base,factory,pack [--bench-quality=low,medium,high]
##  [--bench-seconds=20] [--bench-out=res://../docs/perf/10.1.json]`.
## Each scene is posed by Main's capture poses ("pack" is the landing pose with a crawler pack closing
## in), run at each quality with vsync off, settled, then sampled. Writes one JSON array of
## {quality, scene, fps, frameMs, p95Ms, calls, triangles} and quits. Does nothing unless asked.
extends Node

const SETTLE_FRAMES := 150

var _scenes: PackedStringArray = []
var _qualities: PackedStringArray = ["low", "medium", "high"]
var _seconds := 20.0
var _out := "res://../docs/perf/bench.json"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bench="):
			_scenes = arg.trim_prefix("--bench=").split(",")
		elif arg.begins_with("--bench-quality="):
			_qualities = arg.trim_prefix("--bench-quality=").split(",")
		elif arg.begins_with("--bench-seconds="):
			_seconds = float(arg.trim_prefix("--bench-seconds="))
		elif arg.begins_with("--bench-out="):
			_out = arg.trim_prefix("--bench-out=")
	if not _scenes.is_empty():
		_run.call_deferred()


## The p95 frame time of `frames` (ms): the slow frames a player feels as stutter.
static func p95(frames: PackedFloat32Array) -> float:
	var sorted := frames.duplicate()
	sorted.sort()
	return sorted[mini(sorted.size() - 1, int(ceil(sorted.size() * 0.95)) - 1)]


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var tree := get_tree()
	while tree.current_scene == null or tree.current_scene.get("player") == null:
		await tree.process_frame
	# Untyped: naming Main here would make the pure p95 test compile the whole game.
	var main: Node = tree.current_scene
	var player: Node3D = main.get("player")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var rows: Array[Dictionary] = []
	for scene in _scenes:
		for q in _qualities:
			if not Quality.PRESETS.has(q):
				printerr("bench: no quality %s; use %s" % [q, ", ".join(Quality.ORDER)])
				tree.quit(1)
				return
			main.set("quality", q)
			main.call("_apply_quality")
			_pose(main, scene)
			for f in SETTLE_FRAMES:
				await tree.process_frame
			var frames := PackedFloat32Array()
			var calls := 0
			var triangles := 0
			var start := Time.get_ticks_usec()
			var last := start
			while float(last - start) / 1e6 < _seconds:
				await tree.process_frame
				var now := Time.get_ticks_usec()
				frames.append(float(now - last) / 1000.0)
				last = now
				calls = maxi(calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
				triangles = maxi(triangles, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
			var mean := float(last - start) / 1000.0 / frames.size()
			var row := {"quality": q, "scene": scene, "fps": snappedf(1000.0 / mean, 0.1), "frameMs": snappedf(mean, 0.01),
				"p95Ms": snappedf(p95(frames), 0.01), "calls": calls, "triangles": triangles}
			print("bench ", JSON.stringify(row))
			rows.append(row)
	var f := FileAccess.open(_out, FileAccess.WRITE)
	if f == null:
		printerr("bench: could not write %s: %s" % [_out, error_string(FileAccess.get_open_error())])
		tree.quit(1)
		return
	f.store_string(JSON.stringify(rows, "  ") + "\n")
	print("bench wrote ", ProjectSettings.globalize_path(_out))
	tree.quit(0)


func _pose(main: Node, scene: String) -> void:
	if scene == "pack":
		main.call("_pose_for_shot", "landing")
		var p: Node3D = main.get("player")
		var yaw: float = p.get("view_yaw")
		var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
		if (main.get("creatures") as Array).is_empty():
			main.call("spawn_band", "crawler", p.global_position + ahead * 14.0, 3)
		# The pack must keep attacking for the whole sample, not end it by killing the pilot.
		p.get("vitals").health = 1e9
		return
	main.call("_pose_for_shot", scene)
