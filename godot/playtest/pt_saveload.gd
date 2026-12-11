## Run (not part of verify): godot --headless --path godot -- --check=../playtest/pt_saveload
## Playtest round PT11: save and load mid-play. A bot plays a few minutes of a sandbox world with the real
## controls and the game's own actions: mines nodes with the drill (wearing it), crafts and sets down a
## fabricator and a smelter, smelts, builds a three-cell room (floor, walls, airlock, roof) with an oxygen
## generator and a bed, stores things in a chest outside, drops a pack, fights and kills a crawler (and takes
## its blows), parks a ship on its landing gear, eats, rests in the room until Rested and lets an hour pass.
## Then it saves the way the game does (Main._gather_save, the save's JSON) and loads it back the way
## Continue does (SaveData.parse of that text, a fresh main scene), and diffs everything a player would
## notice: place, vitals, pack, gear wear, buffs, stations, pieces, chest contents, mined nodes, packs on the
## ground, tutorial and goal progress, time of day, ship, the world's air and power. The play, the two
## snapshots and every difference go to /tmp/outhold-playtest/saveload.txt.
extends RefCounted

const SPEED := 4.0

var out := Log.new()


class Log:
	var lines := PackedStringArray()

	func append(line: String) -> void:
		lines.append(line)
		print("saveload ", line)

var tree: SceneTree
var main: Main
var p: VoidPlayer
var stuck := 0


func run(m: Node) -> String:
	main = m as Main
	tree = m.get_tree()
	DirAccess.make_dir_recursive_absolute("/tmp/outhold-playtest")
	await _awake()
	await tree.create_timer(1.0).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	main._tut_posed = true
	Engine.time_scale = SPEED
	out.append("start at %s, sky %.0f s, pack %s" % [_v(p.global_position), main.sky.time, p.inventory])
	await _play()
	Engine.time_scale = 1.0
	_release()
	# Save as write_save does (the file write is skipped in checks), then read it back as Continue does.
	var before := _snap()
	main._gather_save()
	var text := main.save.to_json()
	FileAccess.open("/tmp/outhold-playtest/saveload.save", FileAccess.WRITE).store_string(text)
	var parsed := SaveData.parse(text)
	if parsed.data == null:
		return "the save didn't read back: %s" % parsed.error
	out.append("saved %d bytes at sky %.1f s" % [text.length(), main.sky.time])
	Main.carried = parsed.data
	tree.reload_current_scene()
	for i in 10:
		await tree.process_frame
	main = tree.current_scene as Main
	await _awake()
	var loaded := _snap()
	for i in 120:
		await tree.physics_frame
	var settled := _snap()
	out.append("loaded: sky %.1f s, %.1f s of the day passed while loading" % [main.sky.time, float(loaded.sky) - float(before.sky)])
	var diffs := 0
	for k: String in before:
		if k in ["sky", "creatures"]:
			continue
		var settles := k in ["position", "on_floor", "breathable", "ships"]
		if str(before[k]) != str(loaded[k]) or (settles and str(before[k]) != str(settled[k])):
			diffs += 1
			out.append("DIFF %s" % k)
			out.append("   saved:   %s" % [before[k]])
			out.append("   loaded:  %s" % [loaded[k]])
			out.append("   settled: %s" % [settled[k]])
	out.append("creatures: %s before, %s after (not saved by design)" % [before.creatures, settled.creatures])
	out.append("%d of %d fields differ after the round trip" % [diffs, before.size() - 2])
	out.append("--- saved snapshot ---")
	for k: String in before:
		out.append("%s: %s" % [k, before[k]])
	var f := FileAccess.open("/tmp/outhold-playtest/saveload.txt", FileAccess.WRITE)
	f.store_string("\n".join(out.lines))
	f.close()
	return ""


func _awake() -> void:
	for i in 1500:
		await tree.process_frame
		p = main.player
		if p != null and p.process_mode != Node.PROCESS_MODE_DISABLED:
			return


func _play() -> void:
	# Mine one node of each of the first hour's kinds with the drill.
	for kind: String in ["rock", "iron", "ice", "copper", "rock"]:
		var node := _nearest(kind)
		if node == null:
			out.append("no %s node near" % kind)
			continue
		var d := await _walk_to(node.global_position, 2.2, 40.0)
		var swings := await _mine(node)
		out.append("mined %s: walked %.0f m, %d swings, drill %s, pack %s" % [kind, d, swings, p.condition, p.inventory])
	# A sandbox stash on top, enough for the kits, the room and its machines.
	p.inventory = Inventory.merge(p.inventory, {"stone": 80, "iron_ore": 20, "copper_ore": 6, "ice": 10, "hide": 6, "plate": 12, "ration": 2})
	var spot := p.global_position
	main._on_craft("fabricator_kit")
	p.view_yaw = 0.0
	main._on_place("fabricator_kit")
	await tree.create_timer(0.3).timeout
	main._on_craft("smelter_kit")
	p.view_yaw = PI * 0.5
	main._on_place("smelter_kit")
	await tree.create_timer(0.5).timeout
	for i in 6:
		main._on_craft("iron_ingot")
	main._on_craft("copper_ingot")
	out.append("stations %s, pack %s" % [main.stations.map(func(s: Station) -> String: return "%s %s" % [s.kind, _v(s.position)]), p.inventory])
	# A three-cell room east of here: oxygen generator, bed, and a cell to stand in; a chest outside.
	var c := VoidBuild.cell_of(spot + Vector3(8, 0, 0))
	var y := -INF
	for dx in 3:
		y = maxf(y, main._cell_ground("cell:%d:%d" % [c.x + dx, c.y]))
	y = ceilf(y * 4.0) / 4.0 + 0.05
	var ops: Array[Dictionary] = []
	for dx in 3:
		ops.append({"key": "cell:%d:%d" % [c.x + dx, c.y], "kind": "floor"})
		ops.append({"key": "roof:%d:%d" % [c.x + dx, c.y], "kind": "roof"})
		ops.append({"key": "h:%d:%d" % [c.x + dx, c.y], "kind": "wall"})
		ops.append({"key": "h:%d:%d" % [c.x + dx, c.y + 1], "kind": "wall"})
	ops.append({"key": "v:%d:%d" % [c.x, c.y], "kind": "wall"})
	ops.append({"key": "v:%d:%d" % [c.x + 3, c.y], "kind": "airlock"})
	ops.append({"key": "device:%d:%d" % [c.x, c.y], "kind": "o2_generator"})
	ops.append({"key": "device:%d:%d" % [c.x + 1, c.y], "kind": "bed"})
	var chest := "fac:%d:%d" % [c.x + 1, c.y + 3]
	ops.append({"key": chest, "kind": "chest", "y": main.base.level_for(chest, main._cell_ground(chest))})
	for o: Dictionary in ops:
		var op := {"op": "place", "key": o.key, "kind": o.kind, "y": o.get("y", y), "extra": {"dir": 0}}
		p.global_position = Vector3(VoidBuild.cell_centre(c).x + 3.0, main.terrain_gen.height(VoidBuild.cell_centre(c).x + 3.0, VoidBuild.cell_centre(c).y + 4.0) + 0.3, VoidBuild.cell_centre(c).y + 4.0)
		var why := main.validate_op(op, 1)
		if why != "":
			out.append("place %s %s refused: %s" % [o.kind, o.key, why])
			continue
		main.do_op(op)
	out.append("built %d pieces at floor y %.2f (ground %.2f)" % [main.base.pieces.size(), y, main.terrain_gen.height(VoidBuild.cell_centre(c).x, VoidBuild.cell_centre(c).y)])
	await tree.create_timer(0.5).timeout
	main.do_op({"op": "store", "key": chest, "items": {"stone": 10, "iron_ore": 3}})
	# A pack dropped where it would fall, a few metres off.
	main.do_op({"op": "pack_drop", "x": spot.x - 6.0, "z": spot.z + 6.0, "items": {"ice": 2, "copper_ore": 1}})
	out.append("chest %s, packs %d" % [main.factory.storey(0).machines.get(VoidBuild._cell_from(chest), {}).get("input", {}), main.caches.size()])
	# A crawler at us: fight it with the real swings.
	var crawler := main.spawn_creature("crawler", p.global_position + Vector3(5, 0, 3))
	var hp := p.vitals.health
	await _fight(crawler)
	out.append("crawler %s, hp %.0f -> %.0f (by %s), drill %s" % ["killed" if not is_instance_valid(crawler) or crawler.state == Creature.State.DEAD else "alive", hp, p.vitals.health, p.hurt_by, p.condition])
	# A ship parked on its gear off to the side.
	var sb := ShipBody.new()
	var at := spot + Vector3(-14, 0, -10)
	sb.position = Vector3(at.x, main.terrain_gen.height(at.x, at.z) + 3.0, at.z)
	sb.ship.add(Vector3i(0, 0, 0), "cockpit")
	sb.ship.add(Vector3i(1, 0, 0), "armor")
	sb.ship.add(Vector3i(0, -1, 0), "landing_gear")
	sb.ship.add(Vector3i(1, -1, 0), "landing_gear")
	main._add_ship(sb)
	sb.h2 = 3.0
	sb.hold = {"stone": 5}
	await tree.create_timer(5.0).timeout
	out.append("ship parked at %s, frozen %s" % [_v(sb.global_position), sb.freeze])
	# Eat, let an hour go by, then into the room to rest until Rested.
	out.append("ate %s, meals %s" % [p.eat(), p.meals])
	main.pass_time(3600.0)
	main._use_bed("device:%d:%d" % [c.x + 1, c.y])
	var room := VoidBuild.cell_centre(Vector2i(c.x + 2, c.y))
	p.global_position = Vector3(room.x, y + 0.4, room.y)
	p.view_yaw = PI * 0.5
	for i in 30:
		await tree.physics_frame
	var t := 0.0
	while p.rested <= 0.0 and t < 40.0:
		await tree.create_timer(1.0).timeout
		t += 1.0
	out.append("in the room at %s, on floor %s, breathable %s, rested %.0f s (comfort %d) after %.0f s" % [_v(p.global_position), p.is_on_floor(), p.breathable, p.rested, p.rested_comfort, t])


func _snap() -> Dictionary:
	var s := {}
	s.sky = snappedf(main.sky.time, 0.1)
	s.position = _v1(p.global_position)
	s.view_yaw = snappedf(p.view_yaw, 0.01)
	s.on_floor = p.is_on_floor()
	s.breathable = p.breathable
	s.vitals = "hp %.0f/%.0f st %.0f/%.0f o2 %.0f/%.0f breach %d heat %.0f" % [p.vitals.health, p.vitals.max_health, p.vitals.stamina, p.vitals.max_stamina, p.vitals.oxygen, p.vitals.max_oxygen, p.vitals.breach, p.vitals.heat]
	s.inventory = _sorted(p.inventory)
	s.condition = _sorted(p.condition)
	s.levels = _sorted(p.levels)
	s.meals = _sorted(p.meals, -1)
	s.stims = _sorted(p.stims, -1)
	s.module = p.module
	s.trauma = JSON.stringify(p.trauma, "", true)
	s.rested = "%.0f s comfort %d" % [snappedf(p.rested, 10.0), p.rested_comfort]
	s.stations = main.stations.map(func(st: Station) -> String: return "%s %s yaw %.2f" % [st.kind, _v1(st.global_position), st.rotation.y])
	var keys: Array = main.base.pieces.keys()
	keys.sort()
	s.pieces = keys.map(func(k: String) -> String: return "%s=%s" % [k, main.base.pieces[k]])
	s.factory = JSON.stringify(main._factory_contents(), "", true)
	var mined: Array = main.nodes.mined.keys()
	mined.sort()
	s.mined = mined
	s.caches = main.caches.map(func(ca: Cache) -> String: return "%s %s owner %d" % [_v1(ca.global_position), _sorted(ca.items), ca.owner_key])
	s.told = Array(main.save.told)
	s.goal = main.save.goal
	s.sides = Array(main.save.sides)
	s.achievements = Array(main.save.achievements)
	s.stats = JSON.stringify(main.save.stats, "", true)
	s.bed = main.save.bed
	s.milestone = "%d %s credits %d" % [main.save.milestone, main.save.milestone_paid, main.save.credits]
	s.ships = main.ships.map(func(sh: ShipBody) -> String: return "%s basis %s blocks %d h2 %.1f tank %.1f hold %s frozen %s" % [_v1(sh.global_position), _bas(sh.global_basis), sh.ship.blocks.size(), sh.h2, sh.tank, sh.hold, sh.freeze])
	s.battery = snappedf(main.battery_charge, 0.1)
	s.room_air = snappedf(main.room_air, 0.1)
	s.planet = JSON.stringify(main.planet, "", true)
	s.explored = hash(main.explored)
	s.dug = JSON.stringify(main.terrain_gen.dug_save(), "", true)
	s.defeated = main.defeated.keys()
	s.creatures = main.creatures.size()
	return s


func _sorted(d: Dictionary, digits: int = 2) -> String:
	var keys: Array = d.keys()
	keys.sort()
	return ", ".join(keys.map(func(k: Variant) -> String: return "%s %s" % [k, snappedf(float(d[k]), pow(10.0, -digits)) if d[k] is float else d[k]]))


func _v(v: Vector3) -> String:
	return "(%.0f, %.0f, %.0f)" % [v.x, v.y, v.z]


func _v1(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]


func _bas(b: Basis) -> String:
	return "%.2f %.2f %.2f" % [b.get_euler().x, b.get_euler().y, b.get_euler().z]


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


## Walk to within `near` metres of `to` (flat), facing it; jumps when it stops moving. Returns metres walked.
func _walk_to(to: Vector3, near: float, give_up_frames: float) -> float:
	var walked := 0.0
	var last := p.global_position
	var still := 0
	var frames := 0
	while _flat(p.global_position).distance_to(_flat(to)) > near and frames < give_up_frames * 60 and not p.dead:
		var d := to - p.global_position
		p.view_yaw = atan2(-d.x, -d.z)
		Input.action_press("move_forward")
		await tree.physics_frame
		frames += 1
		var step := _flat(p.global_position).distance_to(_flat(last))
		walked += step
		last = p.global_position
		still = still + 1 if step < 0.01 else 0
		if still > 30:
			stuck += 1
			still = 0
			Input.action_press("jump")
			await tree.physics_frame
			Input.action_release("jump")
	_release()
	for i in 6:
		await tree.physics_frame
	return walked


func _mine(node: Node3D) -> int:
	var swings := 0
	while is_instance_valid(node) and not node.is_queued_for_deletion() and swings < 60 and not p.dead:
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


func _fight(c: Creature) -> void:
	var swings := 0
	while is_instance_valid(c) and c.state != Creature.State.DEAD and swings < 40 and not p.dead:
		var cam: Camera3D = p.camera
		if c.global_position.distance_to(p.global_position) > 2.5:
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
	out.append("fight: %d swings" % swings)
