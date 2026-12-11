## Frame rate on a real GPU (v14 R1): a late base (about 240 machines round the pod: terraformers of every
## tier on floors, a factory of assemblers and constructors on belts) by day and by night, then landings on
## far worlds. Vsync off, so the numbers are the frame's own cost; it fails under SLOWEST. Run it in a window,
## not headless (verify runs it headless, where it only says so), in a save of its own:
## godot --path godot --resolution 1920x1080 -- --check=bench --save-file=user://bench.save
extends RefCounted

var tree: SceneTree
## The rate every sample must hold.
const SLOWEST := 60.0

## "<where>: <fps> fps, <draw calls> draws, <objects> objects, <primitives>k primitives" per sample.
var report: PackedStringArray = []
## The samples under SLOWEST.
var slow: PackedStringArray = []


func m() -> Main:
	return tree.current_scene as Main


func run(start: Node) -> String:
	tree = start.get_tree()
	if DisplayServer.get_name() == "headless":
		print("bench: measures a real frame; run it in a window")
		return ""
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(tree.root.get_viewport_rid(), true)
	Engine.max_fps = 0
	await _ready_scene()
	_late_base()
	var pod := m().pod.global_position
	_stand(pod + Vector3(-6, 0, 10), PI * 0.75)
	m().sky.time = SkyCycle.DAY_SECONDS * 1.42
	await _sample("late base, day")
	m().sky.time = SkyCycle.DAY_SECONDS * 1.9
	await _sample("late base, night")
	for body: String in ["verdance", "shard_belt", "rime"]:
		await _fly(body)
		m().sky.time = floorf(m().sky.time / SkyCycle.DAY_SECONDS + 1.0) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.42
		await _sample(body)
	if not slow.is_empty():
		return "under %.0f fps: %s" % [SLOWEST, ", ".join(slow)]
	return ""


func _ready_scene() -> void:
	for i in 900:
		await tree.process_frame
		var s := m()
		if s != null and s.player != null and s.player.process_mode != Node.PROCESS_MODE_DISABLED:
			return


## Puts down the late base: devices of every terraforming tier on floors in a yard south-east of the pod,
## and a factory in rows west of it.
func _late_base() -> void:
	var c := VoidBuild.cell_of(m().pod.global_position)
	var kinds := ["heater", "vent", "algae_generator", "vegetube", "heater_2", "vent_2", "fusion_heater", "tree_spreader", "heater_3", "vent_3", "biodome", "insect_hive", "fish_farm", "animal_feeder"]
	var n := 0
	for row in 12:
		for col in 15:
			var cell := Vector2i(c.x + 4 + col, c.y + 4 + row)
			var floor_key := "cell:%d:%d" % [cell.x, cell.y]
			var y := float(m().base.level_for(floor_key, m().call("_cell_ground", floor_key)))
			m().base.place(floor_key, "floor", y)
			m().base.place("device:%d:%d" % [cell.x, cell.y], kinds[n % kinds.size()], y)
			n += 1
	for row in 4:
		var line := ["smelter_m", "belt", "constructor", "belt", "assembler", "belt", "foundry", "belt", "manufacturer", "belt", "assembler", "belt", "constructor", "belt", "chest"]
		for i in line.size():
			var key := "fac:%d:%d" % [c.x - 20 + i, c.y + 4 + row * 3]
			m().base.place(key, line[i], float(m().base.level_for(key, m().call("_cell_ground", key))), {"dir": 1})


func _stand(at: Vector3, yaw: float) -> void:
	var p := m().player
	p.global_position = Vector3(at.x, m().terrain_gen.height(at.x, at.z) + 0.3, at.z)
	p.view_yaw = yaw
	p.view_pitch = -0.15


## Five seconds' frames after two to settle: the mean rate and the renderer's counts.
func _sample(where: String) -> void:
	await tree.create_timer(2.0).timeout
	var frames := Engine.get_process_frames()
	var t0 := Time.get_ticks_usec()
	await tree.create_timer(5.0).timeout
	var fps := (Engine.get_process_frames() - frames) / ((Time.get_ticks_usec() - t0) / 1000000.0)
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var objects := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var vp := tree.root.get_viewport_rid()
	var cpu := RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(vp)
	report.append("%s: %.0f fps (render cpu %.1f ms, gpu %.1f), %d draws, %d objects, %dk primitives, %d nodes, %s" % [where, fps, cpu, gpu, draws, objects, prims / 1000, tree.get_node_count(), DisplayServer.window_get_size()])
	if fps < SLOWEST:
		slow.append("%s at %.0f fps" % [where, fps])
	print("bench " + report[-1])


## Off to `dest` the way a pilot goes: a ship past the escape height, then the trip.
func _fly(dest: String) -> void:
	var sb := ShipBody.new()
	sb.position = m().player.global_position + Vector3(0, SolarSystem.ESCAPE_ALTITUDE + 60.0, 0)
	sb.ship.add(Vector3i.ZERO, "cockpit")
	sb.ship.add(Vector3i(0, -1, 0), "hydrogen_thruster", 3)
	sb.ship.add(Vector3i(1, 0, 0), "hydrogen_tank")
	sb.h2 = 100000.0
	m()._add_ship(sb)
	m().player.board(sb)
	await tree.physics_frame
	m().call("travel", dest)
	for i in 60:
		await tree.process_frame
	await _ready_scene()
	var here := m().player
	if here.piloting != null:
		var ship := here.piloting
		ship.global_position.y = m().terrain_gen.height(ship.global_position.x, ship.global_position.z) + 3.0
		m().call("interact")
		# Three metres up the drop still hurts: the first E only warns (v14 PT9), E again.
		if here.piloting != null:
			m().call("interact")
	for i in 30:
		await tree.process_frame
	here.view_pitch = -0.1
