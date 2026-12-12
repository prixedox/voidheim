## Run (not part of verify): godot --headless --path godot --fixed-fps 60 -- --check=../playtest/pt_soak
##   [--pt-minutes=N (game minutes, 150 by default)] [--pt-speed=S (time scale, 4)] [--pt-far=M (walk out, 380 m)]
## Leaks: --pt-minutes=240 --pt-speed=6 (about 40 minutes). Stutter: --pt-speed=1, since at a high time scale
## each frame runs several physics steps and its time says little about a frame at 1x.
## Playtest round PT17: a long session, looking for leaks and stutter. A bot plays a loop for game hours at
## a high time scale with the real controls and the game's own actions: it mines the nearest nodes with the
## drill, crafts ingots at a smelter it set down, builds (a floor and a wall each loop, the wall taken down
## again), walks far out from the pod in a new direction each loop and back (so terrain tiles, node cells,
## rocks, props and plants stream in and out), fights a crawler band spawned at it, drops a pack and picks
## it up, stores what it gathers in a chest, and when it's night walks in through the airlock of a 2x2 room
## (oxygen generator, bed), repairs the generator if a meteor knocked it out, and sleeps; and it saves every
## game minute as the autosave does (Main._gather_save and the save's JSON; the file write is skipped in
## checks). Its oxygen and warmth are kept topped up (a soak, not a survival test), and its health if it
## falls under a third; it can still fall, and wakes at the bed. A kill's slow beat puts the time scale back to 1; the bot restores its speed after it.
## Every game minute it records the Performance monitors (static memory, objects, nodes, orphan nodes,
## resources, the tree's node count, process/physics time) and main's own lists (creatures, packs, pieces,
## stations, node cells and bodies, terrain tiles, rocks, props, plant patches, meteor iron lying about,
## Main's children, the save's size, the pack's weight); every 10 minutes the parents whose child count grew
## most and Main's children by kind; and every frame over 4x the median and 50 ms, with what the bot was
## doing and what streamed in or out that frame. The series, the growth by the pod from early to late, the
## frame times by phase and the spikes go to /tmp/outhold-playtest/soak.txt.
extends RefCounted

const ROOM_OFF := Vector3(16, 0, 6)
const SPIKE_FACTOR := 4.0
const MAX_SPIKES := 60
## Never stored: what the bot works with.
const KEEP := ["iron_blade", "plate", "ration"]

var out := Log.new()
var tree: SceneTree
var main: Main
var p: VoidPlayer
var pod: Pod
var budget := 150.0 * 60.0
var speed := 4.0
var far := 380.0
var phase := "start"
var game_t := 0.0
var stuck := 0
var kills := 0
var sleeps := 0
var saves := 0
var save_ms: Array[float] = []
var save_bytes := 0
var deaths := 0
var repairs := 0
var last_hurt := ""
var topped_hp := 0
var bed_key := ""
var chest_key := ""
var stored := 0
var room_y := 0.0
var room_cell := Vector2i.ZERO
var rows: Array[Dictionary] = []
var spikes := PackedStringArray()
var frame_ms := PackedFloat32Array()
## Phase -> its index in frame_phase, which holds each frame's phase (a packed array: hours of frames).
var phase_ms := {}
var frame_phase := PackedByteArray()
var parents0 := {}
var done := false
var sub := ""


class Log:
	var lines := PackedStringArray()

	func append(line: String) -> void:
		lines.append(line)
		print("soak ", line)


func run(m: Node) -> String:
	main = m as Main
	tree = m.get_tree()
	pod = main.pod
	budget = float(_arg("minutes", "150")) * 60.0
	speed = float(_arg("speed", "4"))
	far = float(_arg("far", "380"))
	DirAccess.make_dir_recursive_absolute("/tmp/outhold-playtest")
	await _awake()
	await tree.create_timer(1.0).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	out.append("start at %s, pod %s, sky %.0f s, budget %.0f game min at x%.0f, walks %.0f m out" % [_v(p.global_position), _v(pod.global_position), main.sky.time, budget / 60.0, speed, far])
	await _setup()
	Engine.time_scale = speed
	_keep_alive()
	_sample_loop()
	var cycle := 0
	while game_t < budget:
		await _cycle(cycle)
		cycle += 1
	done = true
	Engine.time_scale = 1.0
	_release()
	await tree.process_frame
	_report(cycle)
	var f := FileAccess.open("/tmp/outhold-playtest/soak.txt", FileAccess.WRITE)
	f.store_string("\n".join(out.lines))
	f.close()
	return ""


func _awake() -> void:
	for i in 1500:
		await tree.process_frame
		p = main.player
		if p != null and p.process_mode != Node.PROCESS_MODE_DISABLED:
			return


func _arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pt-%s=" % name):
			return a.split("=", true, 1)[1]
	return fallback


## A stash, a smelter by the pod and a two-cell room with an oxygen generator and a bed.
func _setup() -> void:
	p.inventory = Inventory.merge(p.inventory, {"stone": 60, "iron_ore": 20, "copper_ore": 6, "ice": 10, "hide": 4, "plate": 10, "ration": 6, "iron_blade": 1, "fabricator_kit": 1, "smelter_kit": 1})
	p.view_yaw = PI
	main._on_place("fabricator_kit")
	await _frames(10)
	p.view_yaw = PI * 0.5
	main._on_place("smelter_kit")
	await _frames(10)
	room_cell = VoidBuild.cell_of(pod.global_position + ROOM_OFF)
	var c := room_cell
	var y := -INF
	for dx in 2:
		for dz in 2:
			y = maxf(y, main._cell_ground("cell:%d:%d" % [c.x + dx, c.y + dz]))
	y = ceilf(y * 4.0) / 4.0 + 0.05
	room_y = y
	# Two by two cells: the airlock on the east wall of the front row, the generator and the bed in the
	# back row, out of the way to the door.
	var ops: Array[Dictionary] = []
	for dx in 2:
		for dz in 2:
			ops.append({"key": "cell:%d:%d" % [c.x + dx, c.y + dz], "kind": "floor"})
			ops.append({"key": "roof:%d:%d" % [c.x + dx, c.y + dz], "kind": "roof"})
		ops.append({"key": "h:%d:%d" % [c.x + dx, c.y], "kind": "wall"})
		ops.append({"key": "h:%d:%d" % [c.x + dx, c.y + 2], "kind": "wall"})
	for dz in 2:
		ops.append({"key": "v:%d:%d" % [c.x, c.y + dz], "kind": "wall"})
	ops.append({"key": "v:%d:%d" % [c.x + 2, c.y], "kind": "airlock"})
	ops.append({"key": "v:%d:%d" % [c.x + 2, c.y + 1], "kind": "wall"})
	ops.append({"key": "device:%d:%d" % [c.x, c.y + 1], "kind": "o2_generator"})
	ops.append({"key": "device:%d:%d" % [c.x + 1, c.y + 1], "kind": "bed"})
	bed_key = "device:%d:%d" % [c.x + 1, c.y + 1]
	chest_key = "fac:%d:%d" % [c.x + 1, c.y + 4]
	ops.append({"key": chest_key, "kind": "chest"})
	var refused := 0
	var mid := VoidBuild.cell_centre(c)
	p.global_position = Vector3(mid.x + 3.0, main.terrain_gen.height(mid.x + 3.0, mid.y + 6.0) + 0.3, mid.y + 6.0)
	await _frames(2)
	for o: Dictionary in ops:
		refused += 0 if _place(o.key, o.kind, main.base.level_for(o.key, main._cell_ground(o.key)) if o.key.begins_with("fac:") else y) else 1
	out.append("set up: stations %s, %d pieces (%d refused), room floor y %.2f" % [main.stations.map(func(s: Station) -> String: return s.kind), main.base.pieces.size(), refused, y])


func _place(key: String, kind: String, y: float) -> bool:
	var op := {"op": "place", "key": key, "kind": kind, "y": y, "extra": {"dir": 0}}
	var why := main.validate_op(op, 1)
	if why != "":
		out.append("%6.1f min  place %s %s refused: %s" % [game_t / 60.0, kind, key, why])
		return false
	main.do_op(op)
	return true


func _cycle(n: int) -> void:
	await _leave_room()
	# Mine two nodes near where the loop starts (by the pod).
	phase = "mine"
	for kind: String in [["rock", "iron"], ["ice", "copper"]][n % 2]:
		var node := _nearest(kind)
		if node != null and node.global_position.distance_to(p.global_position) < 90.0:
			var t0 := game_t
			await _walk_to(node.global_position, 2.2, 60.0)
			var swings := await _mine(node)
			var left := is_instance_valid(node) and not node.is_queued_for_deletion()
			out.append("%6.1f min  mined %s: %d swings, %s, %.0f s%s" % [game_t / 60.0, kind, swings, "still there" if left else "broke", game_t - t0, (": " + _why_not(node)) if left else ""])
	# Craft at the smelter.
	phase = "craft"
	if not main.stations.is_empty():
		await _walk_to(main.stations[0].global_position, 2.5, 60.0)
		for i in 2:
			main._on_craft("iron_ingot")
	if Inventory.count(p.inventory, "iron_ore") < 10:
		p.inventory = Inventory.merge(p.inventory, {"iron_ore": 10})
	# What's over 5 of anything but the kit goes into the chest, so the pack never weighs the pilot down.
	var spare := {}
	for id: String in p.inventory:
		if not id in KEEP and Inventory.count(p.inventory, id) > 5:
			spare[id] = Inventory.count(p.inventory, id) - 5
	if not spare.is_empty() and main.base.pieces.has(chest_key):
		var cm0 := VoidBuild.cell_centre(VoidBuild._cell_from(chest_key))
		await _walk_to(Vector3(cm0.x, 0, cm0.y + 2.0), 1.5, 30.0)
		var op := {"op": "store", "key": chest_key, "items": spare}
		var why := main.validate_op(op, 1)
		if why == "":
			main.do_op(op)
			stored += 1
		else:
			out.append("%6.1f min  store refused: %s" % [game_t / 60.0, why])
	# Build: a floor and a wall a little further out each loop; the wall comes down again.
	phase = "build"
	var cell := room_cell + Vector2i(-3 - n % 8, 3 + n / 8)
	var fk := "cell:%d:%d" % [cell.x, cell.y]
	var cm := VoidBuild.cell_centre(cell)
	await _walk_to(Vector3(cm.x + 3.0, 0, cm.y + 3.0), 1.5, 30.0)
	_place(fk, "floor", main.base.level_for(fk, main._cell_ground(fk)))
	var wk := "h:%d:%d" % [cell.x, cell.y]
	if _place(wk, "wall", main.base.level_for(fk, main._cell_ground(fk))):
		await _frames(20)
		main.do_op({"op": "remove", "key": wk, "items": {}})
	# Walk far out and back.
	phase = "walk out"
	var a := float(n) * 2.39996
	var to := pod.global_position + Vector3(cos(a), 0, sin(a)) * far
	var t := game_t
	var w := await _walk_to(to, 4.0, 200.0)
	out.append("%6.1f min  loop %d: out %.0f m toward %s in %.0f s, at %s" % [game_t / 60.0, n, w, _v(to), game_t - t, _v(p.global_position)])
	phase = "fight"
	await _band()
	phase = "walk home"
	t = game_t
	w = await _walk_to(pod.global_position + Vector3(4, 0, 4), 4.0, 200.0)
	out.append("%6.1f min  loop %d: home %.0f m in %.0f s" % [game_t / 60.0, n, w, game_t - t])
	# A pack dropped and picked up again.
	phase = "pack"
	var at := p.global_position + Vector3(3, 0, 0)
	main.do_op({"op": "pack_drop", "x": at.x, "z": at.z, "items": {"stone": 1}})
	await _walk_to(at, 0.6, 20.0)
	await _frames(30)
	# Sleep the night through in the bed.
	if Rest.can_sleep(main.sky.time, main.save.body, main.sky.heat) and main.base.pieces.has(bed_key):
		phase = "sleep"
		# In through the airlock to the bed, and out again in the morning.
		await _through_airlock(false)
		await _walk_to(_cell_point(Vector2i.ZERO), 0.8, 30.0)
		# A meteor may have knocked the generator out: the room has no air until it's repaired (E, as a
		# player would, paying from the pack or the chest).
		var o2 := "device:%d:%d" % [room_cell.x, room_cell.y + 1]
		if main.base.is_offline(o2):
			main._repair(o2)
			await _frames(30)
			repairs += 1
			out.append("%6.1f min  repaired the knocked-out oxygen generator: %s" % [game_t / 60.0, "back on" if not main.base.is_offline(o2) else "still out"])
		var before := main.sky.time
		main._use_bed(bed_key)
		sleeps += 1 if main.sky.time > before else 0
		out.append("%6.1f min  bed: slept %.0f s of sky time, room air %.1f, rested %.0f, %s" % [game_t / 60.0, main.sky.time - before, main.room_air, p.rested, "in bed" if p.seated == "lie" else "not lying down, at %s, %s dark enough, %.0f m from the bed" % [_v(p.global_position), "still" if Rest.can_sleep(main.sky.time, main.save.body, main.sky.heat) else "no longer", _flat(p.global_position).distance_to(_flat(_cell_point(Vector2i.ZERO)))]])
		await _frames(30)
		p.get_up()
		await _leave_room()


## Out of the room through the airlock if the pilot is in it (woken in bed, or brought round there after a
## fall); put outside, logged, if the walk fails.
func _leave_room() -> void:
	var c := VoidBuild.cell_of(p.global_position) - room_cell
	if c.x < 0 or c.x > 1 or c.y < 0 or c.y > 1:
		return
	if not await _through_airlock(true):
		out.append("%6.1f min  didn't get out of the room: %s, door open %.2f" % [game_t / 60.0, _state(), main.base.door_open(_airlock())])
		var at := _door_side(true)
		p.global_position = at + Vector3(0, main.terrain_gen.height(at.x, at.z) + 0.3, 0)


func _airlock() -> String:
	return "v:%d:%d" % [room_cell.x + 2, room_cell.y]


## A metre inside (or outside) the airlock, at y 0.
func _door_side(outside: bool) -> Vector3:
	var x := (room_cell.x + 2) * VoidBuild.CELL + (1.2 if outside else -1.2)
	return Vector3(x, 0, (room_cell.y + 0.5) * VoidBuild.CELL)


## Up to the airlock, a wait while it cycles open (as a player would), and through: true if through.
func _through_airlock(leaving: bool) -> bool:
	await _walk_to(_door_side(not leaving), 0.5, 30.0)
	for i in 600:
		if main.base.door_open(_airlock()) >= 0.95:
			break
		await tree.physics_frame
	await _walk_to(_door_side(leaving), 0.5, 15.0)
	return _flat(p.global_position).distance_to(_flat(_door_side(leaving))) <= 0.8


## The middle of the cell `off` from the room's first cell, at y 0.
func _cell_point(off: Vector2i) -> Vector3:
	var m := VoidBuild.cell_centre(room_cell + off)
	return Vector3(m.x, 0, m.y)


## Three crawlers spawned 10 m ahead, fought with the real swings until dead (or 40 s each).
func _band() -> void:
	var ahead := p.global_position + Vector3(-sin(p.view_yaw), 0, -cos(p.view_yaw)) * 10.0
	var band := main.spawn_band("crawler", ahead, 3)
	for c: Creature in band:
		await _fight(c)


func _frames(n: int) -> void:
	for i in n:
		await tree.physics_frame


## The pilot never dies: air, warmth and (when it falls under a third) health topped up. A kill's slow beat
## (Main._slow_beat) puts the time scale back to 1 when it ends; the soak's speed comes back after it.
func _keep_alive() -> void:
	while not done:
		await tree.physics_frame
		if not is_instance_valid(p):
			return
		if Engine.time_scale == 1.0:
			Engine.time_scale = speed
		# Main clears hurt_by as it handles a fall, before this sees it: the last one dealt is kept here.
		if p.hurt_by != "":
			last_hurt = p.hurt_by
		if p.dead:
			deaths += 1
			out.append("%6.1f min  DEAD by %s, during %s (%s)" % [game_t / 60.0, last_hurt, phase, sub])
			while p.dead and not done:
				await tree.physics_frame
		p.vitals.oxygen = p.vitals.max_oxygen
		p.vitals.heat = Cold.MAX
		if p.vitals.health < p.vitals.max_health * 0.33:
			p.vitals.health = p.vitals.max_health
			topped_hp += 1


## Every frame's real time (with its phase); every game minute a row of monitors, and a save as the autosave
## would make it.
func _sample_loop() -> void:
	var next := 0.0
	var next_save := 60.0
	var last := Time.get_ticks_usec()
	while not done:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		game_t += main.get_process_delta_time()
		frame_ms.append(ms)
		if not phase_ms.has(phase):
			phase_ms[phase] = phase_ms.size()
		frame_phase.append(int(phase_ms[phase]))
		if frame_ms.size() > 600 and spikes.size() < MAX_SPIKES:
			var med := _median_recent()
			if ms > med * SPIKE_FACTOR and ms > 50.0:
				spikes.append("%6.1f min  %.0f ms (median %.0f) during %s, at %s, tiles %d pending %d, cells %d, creatures %d; this frame %s" % [game_t / 60.0, ms, med, phase, _v(p.global_position), main.terrain._tiles.size(), main.terrain._pending.size(), main.nodes._cells.size(), main.creatures.size(), _changed()])
		_seen = _counts()
		if game_t >= next_save:
			next_save += 60.0
			var t0 := Time.get_ticks_usec()
			main._gather_save()
			var text := main.save.to_json()
			save_ms.append((Time.get_ticks_usec() - t0) / 1000.0)
			save_bytes = text.length()
			saves += 1
		if game_t >= next:
			next += 60.0
			rows.append(_row())
			var r: Dictionary = rows[-1]
			print("soak row min %d mem %.1f obj %d nodes %d orphans %d res %d creatures %d kills %d topped %d phase %s sub %s at %s st %.0f pack %.0f kg" % [r.min, r.mem_mb, r.objects, r.nodes, r.orphans, r.resources, r.creatures, kills, topped_hp, phase, sub, _v(p.global_position), p.vitals.stamina, r.pack_kg])
			if rows.size() == 3:
				parents0 = _parents()
			elif rows.size() > 3 and rows.size() % 10 == 3:
				_grown_parents()


var _seen := {}


## What streams in and out, counted each frame so a spike shows what changed in it.
func _counts() -> Dictionary:
	return {"tiles": main.terrain._tiles.size(), "tile nodes": main.terrain.get_child_count(), "node cells": main.nodes._cells.size(), "node bodies": main.nodes.get_child_count(), "rocks": main.rocks._built.size(), "props": main.props._built.size() if main.props != null else 0, "plants": main.vegetation._patches.size() if main.vegetation != null else 0, "creatures": main.creatures.size(), "main kids": main.get_child_count(), "points": main.points.built.size()}


func _changed() -> String:
	var now := _counts()
	var parts := PackedStringArray()
	for k: String in now:
		if int(now[k]) != int(_seen.get(k, now[k])):
			parts.append("%s %+d" % [k, int(now[k]) - int(_seen[k])])
	return ", ".join(parts) if not parts.is_empty() else "nothing streamed"


var _recent_med := 0.0
var _recent_at := -1


func _median_recent() -> float:
	if frame_ms.size() - _recent_at < 120 and _recent_at >= 0:
		return _recent_med
	_recent_at = frame_ms.size()
	var s := frame_ms.slice(maxi(0, frame_ms.size() - 600))
	s.sort()
	_recent_med = s[s.size() / 2]
	return _recent_med


func _row() -> Dictionary:
	var r := {}
	r.min = roundi(game_t / 60.0)
	r.mem_mb = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	r.objects = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	r.nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	r.orphans = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	r.resources = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	r.tree = tree.get_node_count()
	r.proc_ms = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	r.phys_ms = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	r.creatures = main.creatures.size()
	r.packs = main.caches.size()
	r.pieces = main.base.pieces.size()
	r.stations = main.stations.size()
	r.node_cells = main.nodes._cells.size()
	r.node_bodies = main.nodes.get_child_count()
	r.node_hp = main.nodes._hp.size()
	r.mined = main.nodes.mined.size()
	r.tiles = main.terrain._tiles.size()
	r.tile_kids = main.terrain.get_child_count()
	r.rocks = main.rocks._built.size()
	r.props = main.props._built.size() if main.props != null else 0
	r.plants = main.vegetation._patches.size() if main.vegetation != null else 0
	r.points = main.points.built.size()
	r.chunks = (main.get("_meteor_chunks") as Array).size()
	r.main_kids = main.get_child_count()
	r.save_kb = save_bytes / 1024.0
	r.pack_kg = Inventory.total_weight(p.inventory)
	r.phase = phase
	return r


## Child count of every node with children, by path, each generated name (@Node3D@1777) given as its
## script's class or its engine class instead, so like parents add up and the fields tell apart.
func _parents() -> Dictionary:
	var d := {}
	var stack: Array = [[tree.root, "root"]]
	while not stack.is_empty():
		var top: Array = stack.pop_back()
		var n: Node = top[0]
		var k := n.get_child_count()
		if k > 0:
			d[top[1]] = int(d.get(top[1], 0)) + k
		for c in n.get_children():
			stack.append([c, "%s/%s" % [top[1], _label(c)]])
	return d


func _label(n: Node) -> String:
	if not String(n.name).begins_with("@"):
		return n.name
	var sc := n.get_script() as Script
	if sc != null and sc.get_global_name() != "":
		return sc.get_global_name()
	return n.get_class()


func _grown_parents() -> void:
	var now := _parents()
	var grown: Array = []
	for k: String in now:
		var g: int = int(now[k]) - int(parents0.get(k, 0))
		if g > 3:
			grown.append([g, k, now[k]])
	grown.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var parts := PackedStringArray()
	for g: Array in grown.slice(0, 6):
		parts.append("%s +%d (%d)" % [g[1], g[0], g[2]])
	out.append("%6.1f min  parents grown since min 2: %s" % [game_t / 60.0, ", ".join(parts) if not parts.is_empty() else "none over 3"])
	out.append("%6.1f min  main's children: %s" % [game_t / 60.0, _main_kinds()])


## Main's children counted by kind (script class or engine class), most first.
func _main_kinds() -> String:
	var d := {}
	for c in main.get_children():
		var k := _label(c) if String(c.name).begins_with("@") else c.get_class()
		d[k] = int(d.get(k, 0)) + 1
	var keys := d.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return d[x] > d[y])
	return ", ".join(keys.map(func(k: String) -> String: return "%s %d" % [k, d[k]]))


func _report(cycles: int) -> void:
	out.append("== %d loops, %.0f game min, %d kills, %d sleeps (%d generator repairs), %d saves (last %.0f kB), %d deaths, health topped %d times, stuck %d, %d trips to the chest, pack %.0f kg" % [cycles, game_t / 60.0, kills, sleeps, repairs, saves, save_bytes / 1024.0, deaths, topped_hp, stuck, stored, Inventory.total_weight(p.inventory)])
	var cols := ["min", "mem_mb", "objects", "nodes", "orphans", "resources", "tree", "proc_ms", "phys_ms", "creatures", "packs", "pieces", "stations", "node_cells", "node_bodies", "node_hp", "mined", "tiles", "tile_kids", "rocks", "props", "plants", "points", "chunks", "main_kids", "save_kb", "pack_kg", "phase"]
	out.append(" ".join(cols))
	for r: Dictionary in rows:
		var parts := PackedStringArray()
		for c: String in cols:
			parts.append("%.1f" % r[c] if r[c] is float else str(r[c]))
		out.append(" ".join(parts))
	# Growth: the rows at the pod (start of a loop) compared, early against late.
	var home := rows.filter(func(r: Dictionary) -> bool: return r.phase in ["mine", "craft", "build"])
	if home.size() >= 4:
		var a: Dictionary = home[1]
		var b: Dictionary = home[-1]
		var parts := PackedStringArray()
		for c: String in ["mem_mb", "objects", "nodes", "orphans", "resources", "tree", "node_cells", "node_bodies", "tiles", "rocks", "props", "plants", "chunks", "main_kids", "pieces", "mined", "save_kb"]:
			parts.append("%s %s -> %s" % [c, _num(a[c]), _num(b[c])])
		out.append("by the pod, min %d vs min %d: %s" % [a.min, b.min, ", ".join(parts)])
	var sorted := frame_ms.duplicate()
	sorted.sort()
	if not sorted.is_empty():
		out.append("frames %d: median %.1f ms, p95 %.1f, p99 %.1f, max %.1f" % [sorted.size(), sorted[sorted.size() / 2], sorted[int(sorted.size() * 0.95)], sorted[int(sorted.size() * 0.99)], sorted[-1]])
	for ph: String in phase_ms:
		var s := PackedFloat32Array()
		for i in frame_ms.size():
			if frame_phase[i] == int(phase_ms[ph]):
				s.append(frame_ms[i])
		s.sort()
		out.append("  %-10s %6d frames: median %.1f ms, p99 %.1f, max %.1f" % [ph, s.size(), s[s.size() / 2], s[int(s.size() * 0.99)], s[-1]])
	if not save_ms.is_empty():
		var s := save_ms.duplicate()
		s.sort()
		out.append("saves: median %.1f ms, max %.1f ms, first %.1f, last %.1f" % [s[s.size() / 2], s[-1], save_ms[0], save_ms[-1]])
	out.append("spikes over %.0fx the median and 50 ms (%d logged):" % [SPIKE_FACTOR, spikes.size()])
	for s in spikes:
		out.append(s)


func _state() -> String:
	var cols := PackedStringArray()
	for k in p.get_slide_collision_count():
		var c := p.get_slide_collision(k).get_collider() as Node
		if c != null:
			cols.append("%s (%s under %s) normal %s" % [c.name, c.get_meta("kind", c.get_class()), c.get_parent().name, p.get_slide_collision(k).get_normal().snappedf(0.01)])
	return "against [%s], seated '%s', at %s, process %s, ground collision %s, on floor %s, velocity %s, piloting %s, dead %s, stamina %.0f" % [", ".join(cols), p.seated, _v(p.global_position), p.process_mode, main.terrain.has_collision_at(p.global_position.x, p.global_position.z), p.is_on_floor(), p.velocity, p.piloting, p.dead, p.vitals.stamina]


func _num(v: Variant) -> String:
	return "%.1f" % v if v is float else str(v)


func _v(v: Vector3) -> String:
	return "(%.0f, %.0f, %.0f)" % [v.x, v.y, v.z]


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _release() -> void:
	for a: String in ["move_forward", "sprint", "jump"]:
		Input.action_release(a)


func _nearest(kind: String) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for body in main.nodes.find_children("*", "StaticBody3D", false, false):
		var b := body as Node3D
		if not is_instance_valid(b) or b.is_queued_for_deletion() or b.get_meta("kind", "") != kind:
			continue
		var d := b.global_position.distance_to(p.global_position)
		if d < best_d:
			best_d = d
			best = b
	return best


## Walk to within `near` metres of `to` (flat), facing it, sprinting while there's stamina; jumps when it
## stops moving, and fights what comes at it. Returns metres walked. Gives up after `give_up` game seconds.
func _walk_to(to: Vector3, near: float, give_up: float) -> float:
	var walked := 0.0
	var last := p.global_position
	var still := 0
	var t := game_t
	var side := 0
	var turn := 1.4
	var fights := 0
	while _flat(p.global_position).distance_to(_flat(to)) > near and game_t - t < give_up and not p.dead:
		var c := _attacker() if fights < 3 else null
		sub = "walk"
		if c != null:
			fights += 1
			_release()
			await _fight(c)
			last = p.global_position
			continue
		var d := to - p.global_position
		p.view_yaw = atan2(-d.x, -d.z) + (turn if side > 0 else 0.0)
		side = maxi(0, side - 1)
		Input.action_press("move_forward")
		if p.vitals.stamina > 20.0:
			Input.action_press("sprint")
		elif p.vitals.stamina < 2.0:
			Input.action_release("sprint")
		await tree.physics_frame
		var step := _flat(p.global_position).distance_to(_flat(last))
		walked += step
		last = p.global_position
		still = still + 1 if step < 0.01 else 0
		if still > 30:
			stuck += 1
			if stuck % 20 == 1:
				out.append("%6.1f min  stuck (%d) during %s: %s" % [game_t / 60.0, stuck, phase, _state()])
			still = 0
			side = 90
			turn = -turn * (1.0 if stuck % 3 else 1.6)
			Input.action_press("jump")
			await tree.physics_frame
			Input.action_release("jump")
	_release()
	await _frames(6)
	return walked


func _mine(node: Node3D) -> int:
	var swings := 0
	var fights := 0
	while is_instance_valid(node) and not node.is_queued_for_deletion() and swings < 60 and not p.dead:
		sub = "mine swing %d" % swings
		var foe := _attacker()
		if foe != null and fights < 2:
			fights += 1
			await _fight(foe)
			continue
		var cam: Camera3D = p.camera
		var aim := node.global_position + Vector3(0, 0.5, 0)
		var d := (aim - cam.global_position).normalized()
		p.view_yaw = atan2(-d.x, -d.z)
		p.view_pitch = asin(clampf(d.y, -1.0, 1.0))
		await tree.physics_frame
		p.call("_try_swing")
		swings += 1
		for i in 40:
			await tree.physics_frame
			if not is_instance_valid(node) or node.is_queued_for_deletion():
				break
			if float(p.get("_swing_cooldown")) <= 0.0 and i > 12:
				break
		if p.vitals.stamina < 10.0:
			for i in 600:
				if p.vitals.stamina >= 60.0:
					break
				await tree.physics_frame
	return swings


## What the camera's ray meets aimed at a node the swings didn't break, how far, and the drill's state.
func _why_not(node: Node3D) -> String:
	var cam: Camera3D = p.camera
	var aim := node.global_position + Vector3(0, 0.5, 0)
	var ray := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + (aim - cam.global_position).normalized() * 12.0)
	ray.exclude = [p.get_rid()]
	var hit := p.get_world_3d().direct_space_state.intersect_ray(ray)
	var drill := Gear.best(p.inventory, "drill")
	var near := main.creatures.filter(func(c: Creature) -> bool: return is_instance_valid(c) and c.state != Creature.State.DEAD and c.global_position.distance_to(p.global_position) < 4.0).size()
	return "ray meets %s at %.1f m (node %.1f m), drill %s%s, %d creatures within 4 m, hp %s" % [
		(hit.collider as Node).name + " (" + str((hit.collider as Node).get_meta("kind", (hit.collider as Node).get_parent().name)) + ")" if not hit.is_empty() else "nothing",
		(hit.position as Vector3).distance_to(cam.global_position) if not hit.is_empty() else 0.0, aim.distance_to(cam.global_position),
		drill, " (worn)" if Gear.is_worn(p.condition, drill) else "", near, main.nodes._hp.get(node.get_meta("node_id", ""), "full")]


## A living creature within 4 m, or null.
func _attacker() -> Creature:
	for c: Creature in main.creatures:
		if is_instance_valid(c) and c.state != Creature.State.DEAD and c.global_position.distance_to(p.global_position) < 4.0:
			return c
	return null


func _fight(c: Creature) -> void:
	var swings := 0
	var t := game_t
	while is_instance_valid(c) and c.state != Creature.State.DEAD and game_t - t < 20.0 and not p.dead:
		sub = "fight %s %.0f m %d swings" % [c.kind, c.global_position.distance_to(p.global_position), swings]
		var cam: Camera3D = p.camera
		if c.global_position.distance_to(p.global_position) > 2.5:
			if c.global_position.distance_to(p.global_position) > 30.0:
				break
			var d0 := c.global_position - p.global_position
			p.view_yaw = atan2(-d0.x, -d0.z)
			Input.action_press("move_forward")
			await tree.physics_frame
			Input.action_release("move_forward")
			continue
		var d := (c.global_position + Vector3(0, 0.4, 0) - cam.global_position).normalized()
		p.view_yaw = atan2(-d.x, -d.z)
		p.view_pitch = asin(clampf(d.y, -1.0, 1.0))
		await tree.physics_frame
		p.call("_try_swing")
		swings += 1
		for i in 30:
			await tree.physics_frame
			if float(p.get("_swing_cooldown")) <= 0.0 and i > 10:
				break
	if not is_instance_valid(c) or c.state == Creature.State.DEAD:
		kills += 1
	p.view_pitch = 0.0
