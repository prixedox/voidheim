## Run (not part of verify): cd godot && timeout 1500 godot --headless --path . -- --check=../playtest/pt_larder
## Playtest round PT18, food and farming. A bot starts a fresh sandbox world and logs the food on hand, F with
## nothing to eat, the points that hold food and seeds and how far off they lie; walks with the real controls
## to the nearest supply cache and searches it (E), then eats (F) and reads the meals line on the HUD and the
## max health and stamina. With a sandbox stash it builds a room with an oxygen generator, two planters and a
## hydroponic shelf, tries a planter in the open, and farms through several game days: aims at each planter
## and presses E (the real interact) to plant, ask how long, harvest when ripe and replant, eats (F) when a
## meal slot is free, and once "First Harvest" (carry 20 lichen) is met builds a galley and cooks. It logs each
## crop's growth time against Farm and the "ripe in N minutes" line, yields, stalls, the side goal's time and
## every hurt with what did it. Then it sets a crawler outside two walls and outside the airlock (does it get
## in?), and saves and loads (Main._gather_save, a fresh main scene) to diff the planters and crops.
## Report: /tmp/outhold-playtest/larder.txt.
extends RefCounted

const SPEED := 12.0
## Game seconds of farming.
const DAYS := 4.0

var out := PackedStringArray()
var tree: SceneTree
var main: Main
var p: VoidPlayer
var stuck := 0
## planter key -> {planted (sky), said (minutes the HUD gave), crop}
var beds := {}
var yields := {}
var harvests := 0
var aim_misses := 0
var t_start := 0.0
var goal_at := -1.0
var lichen_got := 0


func _log(line: String) -> void:
	out.append(line)
	print("larder ", line)


func run(m: Node) -> String:
	main = m as Main
	tree = m.get_tree()
	DirAccess.make_dir_recursive_absolute("/tmp/outhold-playtest")
	await _awake()
	await tree.create_timer(1.0).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	t_start = main.sky.time
	var pod_at := main.pod.global_position
	_log("start sky %.0f s (day %.0f s), pack %s, food in pack: %s" % [main.sky.time, SkyCycle.DAY_SECONDS, p.inventory, _food()])
	_log("F with nothing: \"%s\"" % await _press("eat"))
	_points(pod_at)
	_watch()
	await _cache_run()
	await _eat_and_read()
	await _farm()
	await _visitors()
	await _saveload()
	var f := FileAccess.open("/tmp/outhold-playtest/larder.txt", FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	return ""


func _awake() -> void:
	for i in 1500:
		await tree.process_frame
		p = main.player
		if p != null and p.process_mode != Node.PROCESS_MODE_DISABLED:
			return


func _now() -> float:
	return main.sky.time - t_start


func _msg() -> String:
	return (main.hud.get("_message") as Label).text


## Press an action the way a key does (an input event through the game's own handlers); returns the HUD line.
func _press(action: String) -> String:
	var before := _msg()
	(main.hud.get("_message") as Label).text = ""
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await tree.process_frame
	await tree.process_frame
	var ev2 := InputEventAction.new()
	ev2.action = action
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await tree.process_frame
	var said := _msg()
	return said if said != "" else "(no message; before: %s)" % before


func _food() -> String:
	var parts := PackedStringArray()
	for id: String in p.inventory:
		if Food.DEFS.has(id) or Farm.crop_of(id) != "" or Farm.CROPS.has(id):
			parts.append("%s %d" % [id, p.inventory[id]])
	return ", ".join(parts) if not parts.is_empty() else "none"


## The points holding food or seeds, nearest the pod first.
func _points(pod_at: Vector3) -> void:
	var rows := []
	for pt: Dictionary in main.points.points:
		var loot: Dictionary = Points.LOOT[pt.kind]
		var fed := loot.keys().filter(func(i: String) -> bool: return Food.DEFS.has(i) or Farm.crop_of(i) != "")
		if fed.is_empty():
			continue
		rows.append([Vector2(pt.x - pod_at.x, pt.z - pod_at.z).length(), pt.kind, fed])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_log("%d points hold food or seeds; the nearest:" % rows.size())
	for r: Array in rows.slice(0, 8):
		_log("   %4.0f m  %-13s %s" % [r[0], r[1], r[2]])


## Walk to the nearest supply cache with the real controls and search it (E).
func _cache_run() -> void:
	var best := {}
	var best_d := INF
	for pt: Dictionary in main.points.points:
		var d := Vector2(pt.x - p.global_position.x, pt.z - p.global_position.z).length()
		if pt.kind == "supply_cache" and d < best_d:
			best_d = d
			best = pt
	if best.is_empty():
		_log("no supply cache in the world")
		return
	Engine.time_scale = 3.0
	var t := _now()
	var o2 := p.vitals.oxygen
	var to := Vector3(best.x, 0, best.z)
	var walked := await _walk_to(to, 1.6, 90.0)
	Engine.time_scale = 1.0
	_log("walked %.0f m to the supply cache %.0f m off in %.0f game s, air %.0f -> %.0f, stuck %d, dead %s" % [walked, best_d, _now() - t, o2, p.vitals.oxygen, stuck, p.dead])
	if _flat(p.global_position).distance_to(_flat(to)) > 3.0:
		_log("   didn't reach it; teleported beside it (bot)")
		p.global_position = Vector3(best.x + 1.2, main.terrain_gen.height(best.x + 1.2, best.z) + 0.5, best.z)
		await tree.create_timer(0.3).timeout
	var had := p.inventory.duplicate()
	main.interact()
	await tree.create_timer(0.3).timeout
	var got := {}
	for id: String in p.inventory:
		var n := int(p.inventory[id]) - int(had.get(id, 0))
		if n > 0:
			got[id] = n
	_log("searched it: \"%s\", got %s" % [_msg(), got])
	_log("food in pack now: %s" % _food())


func _eat_and_read() -> void:
	var hp := p.vitals.max_health
	var st := p.vitals.max_stamina
	var said := await _press("eat")
	await tree.create_timer(0.3).timeout
	var meals_label := main.hud.get("_meals") as Label
	_log("F: \"%s\"; meals %s; HUD meals line %s \"%s\"; max health %.0f -> %.0f, stamina %.0f -> %.0f" % [said, p.meals, "shown" if meals_label.is_visible_in_tree() else "HIDDEN", meals_label.text, hp, p.vitals.max_health, st, p.vitals.max_stamina])
	said = await _press("eat")
	_log("F again with %s: \"%s\", meals %s" % [_food(), said, p.meals])


var room_cell := Vector2i.ZERO
var floor_y := 0.0
var keys: Array[String] = []
var galley_built := false


func _farm() -> void:
	# The sandbox stash: what the room, planters, shelf and a galley kit cost, and seeds a few caches give.
	p.inventory = Inventory.merge(p.inventory, {"stone": 200, "plate": 40, "glass": 20, "ice": 40, "silica": 30, "steel": 10, "circuit": 6, "iron_ingot": 10, "copper_ingot": 6, "iron_ore": 10, "copper_ore": 4})
	var spot := main.pod.global_position + Vector3(14, 0, 6)
	room_cell = VoidBuild.cell_of(spot)
	var c := room_cell
	var y := -INF
	for dx in 3:
		for dy in 2:
			y = maxf(y, main._cell_ground("cell:%d:%d" % [c.x + dx, c.y + dy]))
	floor_y = ceilf(y * 4.0) / 4.0 + 0.05
	var ops: Array[Dictionary] = []
	for dx in 3:
		for dy in 2:
			ops.append({"key": "cell:%d:%d" % [c.x + dx, c.y + dy], "kind": "floor"})
			ops.append({"key": "roof:%d:%d" % [c.x + dx, c.y + dy], "kind": "roof"})
		ops.append({"key": "h:%d:%d" % [c.x + dx, c.y], "kind": "wall"})
		ops.append({"key": "h:%d:%d" % [c.x + dx, c.y + 2], "kind": "wall"})
	for dy in 2:
		ops.append({"key": "v:%d:%d" % [c.x, c.y + dy], "kind": "wall"})
	ops.append({"key": "v:%d:%d" % [c.x + 3, c.y], "kind": "wall"})
	ops.append({"key": "v:%d:%d" % [c.x + 3, c.y + 1], "kind": "airlock"})
	ops.append({"key": "device:%d:%d" % [c.x, c.y], "kind": "o2_generator"})
	ops.append({"key": "device:%d:%d" % [c.x + 1, c.y], "kind": "planter"})
	ops.append({"key": "device:%d:%d" % [c.x + 2, c.y], "kind": "planter"})
	ops.append({"key": "device:%d:%d" % [c.x, c.y + 1], "kind": "hydro_shelf"})
	var outside := "device:%d:%d" % [c.x + 5, c.y + 1]
	ops.append({"key": "cell:%d:%d" % [c.x + 5, c.y + 1], "kind": "floor"})
	ops.append({"key": outside, "kind": "planter"})
	var paid := {}
	for o: Dictionary in ops:
		var op := {"op": "place", "key": o.key, "kind": o.kind, "y": floor_y, "extra": {"dir": 0}}
		p.global_position = _cell_spot(Vector2i(c.x + 4, c.y + 3), 0.4)
		var why := main.validate_op(op, 1)
		if why != "":
			_log("place %s %s refused: %s" % [o.kind, o.key, why])
			continue
		var cost := main.cost_of(VoidBuild.PIECES[o.kind].cost)
		var after: Variant = Inventory.pay(p.inventory, cost)
		if after == null:
			_log("can't pay %s for %s" % [cost, o.kind])
			continue
		p.inventory = after
		paid = Inventory.merge(paid, cost)
		main.do_op(op)
	_log("built a 3x2 room at cell %s floor y %.2f (two planters, a hydro shelf, an oxygen generator) and a planter in the open; paid %s" % [c, floor_y, paid])
	keys = ["device:%d:%d" % [c.x + 1, c.y], "device:%d:%d" % [c.x + 2, c.y], "device:%d:%d" % [c.x, c.y + 1]]
	await tree.create_timer(0.5).timeout
	# The planter in the open, from beside it.
	p.global_position = _cell_spot(Vector2i(c.x + 6, c.y + 1), 0.4)
	await tree.create_timer(0.3).timeout
	var said := await _use(outside)
	_log("E on the planter in the open: \"%s\", choices open %s" % [said, main.choices.visible])
	main.choices.close()
	# Into the room's free cells, facing the planters.
	p.global_position = _cell_spot(Vector2i(c.x + 1, c.y + 1), 0.4)
	for i in 30:
		await tree.physics_frame
	_log("in the room: breathable %s, room air %.0f, life share %.2f, power share %.2f" % [p.breathable, main.room_air, main.life_share, main.base.power])
	for k: String in keys:
		await _plant(k)
	for line: String in LogPanel._sides(main.save.sides).split("\n"):
		if line.contains("First Harvest"):
			_log("the log (L) shows the side goal as: %s (carrying %d lichen)" % [line, Inventory.count(p.inventory, "lichen")])
	Engine.time_scale = SPEED
	var last_report := 0.0
	var hp_low := p.vitals.health
	var end := _now() + DAYS * SkyCycle.DAY_SECONDS
	while _now() < end and not p.dead:
		await tree.create_timer(0.25).timeout
		hp_low = minf(hp_low, p.vitals.health)
		# Stay in the room's free cell.
		if _flat(p.global_position).distance_to(_flat(_cell_spot(Vector2i(c.x + 1, c.y + 1), 0.0))) > 1.5:
			p.global_position = _cell_spot(Vector2i(c.x + 1, c.y + 1), 0.4)
		for k: String in keys:
			var bp: Dictionary = main.base.pieces[k]
			if not bp.has("crop"):
				await _plant(k)
			elif Farm.ripe(bp.crop, bp.since, main.sky.time, bp.kind):
				await _harvest(k)
		if p.meals.size() < Food.MAX_MEALS and Food.pick(p.inventory, p.meals) != "":
			var ate := await _press("eat")
			_log("%6.0f s  F: \"%s\" (meals %s, max hp %.0f)" % [_now(), ate, _meals_text(), p.vitals.max_health])
		if goal_at < 0.0 and main.save.sides.has("outhold_harvest"):
			goal_at = _now()
			_log("%6.0f s  SIDE GOAL First Harvest done (%.1f days into farming, %d harvests); HUD \"%s\"; pack %s" % [goal_at, goal_at / SkyCycle.DAY_SECONDS, harvests, _msg(), _food()])
		if goal_at >= 0.0:
			await _cook()
		if _now() - last_report > 600.0:
			last_report = _now()
			_log("%6.0f s  day %.2f, daylight %.2f, room air %.0f, breathable %s, hp %.0f/%.0f, heat %.0f, lichen %d, %s" % [_now(), _now() / SkyCycle.DAY_SECONDS, main.sky.daylight(), main.room_air, p.breathable, p.vitals.health, p.vitals.max_health, p.vitals.heat, Inventory.count(p.inventory, "lichen"), _beds_text()])
	Engine.time_scale = 1.0
	_log("farmed %.0f game s (%.1f days): %d harvests, yields %s, lichen carried %d (%d grown), lowest hp %.0f, aim misses %d, %s" % [_now(), _now() / SkyCycle.DAY_SECONDS, harvests, yields, Inventory.count(p.inventory, "lichen"), lichen_got, hp_low, aim_misses, "First Harvest at %.0f s" % goal_at if goal_at >= 0.0 else "First Harvest NOT met"])
	_log("food in pack: %s; meals %s; stats meals %s" % [_food(), _meals_text(), main.save.stats.get("meals", 0)])


func _meals_text() -> String:
	return ", ".join(p.meals.keys().map(func(id: String) -> String: return "%s %.0fs" % [id, p.meals[id]]))


func _beds_text() -> String:
	var parts := PackedStringArray()
	for k: String in keys:
		var bp: Dictionary = main.base.pieces[k]
		parts.append("%s %s %.0f%%" % [bp.kind, bp.get("crop", "empty"), 100.0 * Farm.growth(bp.crop, bp.since, main.sky.time, bp.kind) if bp.has("crop") else 0.0])
	return ", ".join(parts)


func _cell_spot(cell: Vector2i, up: float) -> Vector3:
	var mid := VoidBuild.cell_centre(cell)
	var ground := main.terrain_gen.height(mid.x, mid.y)
	var on := floor_y if main.base.pieces.has("cell:%d:%d" % [cell.x, cell.y]) else ground
	return Vector3(mid.x, maxf(on, ground) + up, mid.y)


## Aim the camera at the piece `key` and press E (interact); returns the HUD line.
func _use(key: String) -> String:
	var node := main.base.get("_nodes")[key] as Node3D
	var cam: Camera3D = p.camera
	var aim := node.global_position + Vector3(0, 0.5, 0)
	for i in 3:
		var d := (aim - cam.global_position).normalized()
		p.view_yaw = atan2(-d.x, -d.z)
		p.view_pitch = asin(clampf(d.y, -1.0, 1.0))
		await tree.physics_frame
	var hit: Variant = main._aim_point()
	if hit == null or main.base.key_of((hit as Dictionary).collider) != key:
		aim_misses += 1
		(main.hud.get("_message") as Label).text = ""
		main._use_planter(key)
		return _msg()
	(main.hud.get("_message") as Label).text = ""
	return await _press("interact")


## Plant the best seed carried in `key` through the choice panel (lichen first until First Harvest).
func _plant(key: String) -> void:
	var said := await _use(key)
	if not main.choices.visible:
		if not beds.has(key) or beds[key].get("told", "") != said:
			_log("%6.0f s  %s %s: no seeds offered: \"%s\" (pack %s)" % [_now(), main.base.pieces[key].kind, key, said, _food()])
			beds[key] = {"told": said}
		return
	var order := ["lichen_spores", "tuber_eye", "frost_bean_seed", "melon_seed"] if goal_at < 0.0 else ["melon_seed", "frost_bean_seed", "tuber_eye", "lichen_spores"]
	var seed := ""
	for s: String in order:
		if Inventory.count(p.inventory, s) > 0:
			seed = s
			break
	main.choices.picked.emit("plant:" + seed)
	main.choices.close()
	await tree.process_frame
	var bp: Dictionary = main.base.pieces[key]
	if not bp.has("crop"):
		_log("%6.0f s  planting %s in %s failed" % [_now(), seed, key])
		return
	var again := await _use(key)
	beds[key] = {"planted": bp.since, "said": again, "crop": bp.crop}
	_log("%6.0f s  planted %s in the %s; E again: \"%s\" (Farm says %.0f s)" % [_now(), bp.crop, bp.kind, again, Farm.grow_time(bp.crop, bp.kind)])


func _harvest(key: String) -> void:
	var bp: Dictionary = main.base.pieces[key]
	var crop: String = bp.crop
	var took := main.sky.time - float(bp.since)
	var had := p.inventory.duplicate()
	var said := await _use(key)
	await tree.process_frame
	var got := {}
	for id: String in p.inventory:
		var n := int(p.inventory[id]) - int(had.get(id, 0))
		if n > 0:
			got[id] = n
			yields[id] = int(yields.get(id, 0)) + n
	if got.is_empty():
		_log("%6.0f s  E on the ripe %s in %s gave nothing: \"%s\"" % [_now(), crop, key, said])
		return
	harvests += 1
	lichen_got += int(got.get("lichen", 0))
	_log("%6.0f s  harvested %s from the %s after %.0f s (Farm %.0f): %s; lichen carried %d" % [_now(), crop, bp.kind, took, Farm.grow_time(crop, bp.kind), got, Inventory.count(p.inventory, "lichen")])


## Once First Harvest is met: a galley by the room, and lichen bread from the spare lichen.
func _cook() -> void:
	if not galley_built:
		galley_built = true
		var r: Variant = Recipes.make("galley_kit", p.inventory, ["fabricator"])
		if r == null:
			_log("can't make a galley kit from %s" % p.inventory)
			return
		p.inventory = r
		p.global_position = _cell_spot(Vector2i(room_cell.x + 5, room_cell.y + 3), 0.4)
		p.view_yaw = 0.0
		await tree.physics_frame
		main._on_place("galley_kit")
		await tree.create_timer(0.3).timeout
		_log("%6.0f s  galley set down: stations %s" % [_now(), main.stations.map(func(s: Station) -> String: return s.kind)])
		p.global_position = _cell_spot(Vector2i(room_cell.x + 1, room_cell.y + 1), 0.4)
	if Inventory.count(p.inventory, "lichen") >= 24 and Inventory.count(p.inventory, "lichen_bread") == 0:
		var back := p.global_position
		p.global_position = _cell_spot(Vector2i(room_cell.x + 5, room_cell.y + 3), 0.4)
		await tree.physics_frame
		main._on_craft("lichen_bread")
		_log("%6.0f s  at the galley: \"%s\", near %s, lichen %d, bread %d" % [_now(), _msg(), main.stations_near(p.global_position), Inventory.count(p.inventory, "lichen"), Inventory.count(p.inventory, "lichen_bread")])
		p.global_position = back


## Creatures at the farm room: a crawler set down outside each wall and outside the airlock, the pilot
## kept in the room; whether it gets in, and what it costs the pilot.
func _visitors() -> void:
	var c := room_cell
	var inside := _cell_spot(Vector2i(c.x + 1, c.y + 1), 0.4)
	var door := VoidBuild.cell_centre(Vector2i(c.x + 3, c.y + 1))
	for side: Array in [["north wall", Vector3(0, 0, -9)], ["west wall", Vector3(-7, 0, 0)], ["the airlock", Vector3(door.x - inside.x + 6.0, 0, door.y - inside.z)]]:
		p.global_position = inside
		p.vitals.health = p.vitals.max_health
		var cr: Creature = main.spawn_creature("crawler", inside + (side[1] as Vector3))
		var lost := 0.0
		var got_in := -1.0
		var t := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < 15000 and is_instance_valid(cr):
			var hp := p.vitals.health
			await tree.physics_frame
			lost += maxf(0.0, hp - p.vitals.health)
			p.global_position = Vector3(inside.x, p.global_position.y, inside.z)
			if got_in < 0.0 and main.base.breathable(cr.global_position):
				got_in = (Time.get_ticks_msec() - t) / 1000.0
		_log("a crawler outside %s: %s, pilot lost %.0f hp in 15 s, it ended at %s (floor y %.2f)" % [side[0], "came INTO the room after %.1f s" % got_in if got_in >= 0.0 else "stayed out", lost, cr.global_position.snappedf(0.01) if is_instance_valid(cr) else "gone", floor_y])
		if is_instance_valid(cr):
			cr.queue_free()
		await tree.physics_frame


## Save as the game does, load into a fresh main scene, and diff the farm.
func _saveload() -> void:
	var before := _farm_snap()
	main._gather_save()
	var text := main.save.to_json()
	var parsed := SaveData.parse(text)
	if parsed.data == null:
		_log("the save didn't read back: %s" % parsed.error)
		return
	Main.carried = parsed.data
	tree.reload_current_scene()
	for i in 10:
		await tree.process_frame
	main = tree.current_scene as Main
	await _awake()
	for i in 90:
		await tree.process_frame
	var after := _farm_snap()
	_log("save/load: sky %.1f -> %.1f" % [before.sky, after.sky])
	var diffs := 0
	for k: String in before:
		if k == "sky":
			continue
		if str(before[k]) != str(after[k]):
			diffs += 1
			_log("   DIFF %s\n      saved:  %s\n      loaded: %s" % [k, before[k], after[k]])
		else:
			_log("   same %s: %s" % [k, before[k]])
	_log("save/load: %d farm fields differ" % diffs)


func _farm_snap() -> Dictionary:
	var s := {"sky": main.sky.time}
	for k: String in keys:
		var bp: Dictionary = main.base.pieces.get(k, {})
		var node := (main.base.get("_nodes") as Dictionary).get(k) as Node3D
		var crop := node.get_node_or_null("Crop") as Node3D if node != null else null
		s[k] = "%s crop %s since %.1f growth %.2f look %.2f" % [bp.get("kind", "MISSING"), bp.get("crop", "-"), float(bp.get("since", 0.0)), Farm.growth(bp.crop, bp.since, main.sky.time, bp.kind) if bp.has("crop") else 0.0, crop.scale.x if crop != null else -1.0]
	s["pack food"] = ""
	var parts := PackedStringArray()
	for id: String in main.player.inventory:
		if Food.DEFS.has(id) or Farm.crop_of(id) != "" or Farm.CROPS.has(id):
			parts.append("%s %d" % [id, main.player.inventory[id]])
	parts.sort()
	s["pack food"] = ", ".join(parts)
	s["meals"] = ", ".join(main.player.meals.keys().map(func(id: String) -> String: return "%s %.0f" % [id, snappedf(float(main.player.meals[id]), 10.0)]))
	s["sides"] = Array(main.save.sides)
	return s


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _release() -> void:
	for a: String in ["move_forward", "sprint", "jump"]:
		Input.action_release(a)


## Walk to within `near` metres of `to` (flat), facing it, sprinting while there's stamina; jumps when stuck.
func _walk_to(to: Vector3, near: float, give_up: float) -> float:
	var walked := 0.0
	var last := p.global_position
	var still := 0
	var t := _now()
	while _flat(p.global_position).distance_to(_flat(to)) > near and _now() - t < give_up and not p.dead:
		var d := to - p.global_position
		p.view_yaw = atan2(-d.x, -d.z)
		Input.action_press("move_forward")
		await tree.physics_frame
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


## Every hurt the pilot takes, with what did it and what's near.
func _watch() -> void:
	var hp := p.vitals.health
	var last_log := -100.0
	var lost := 0.0
	while is_instance_valid(p) and not p.dead:
		await tree.physics_frame
		if not is_instance_valid(p):
			return
		if p.vitals.health < hp - 0.05:
			lost += hp - p.vitals.health
			if _now() - last_log > 30.0:
				last_log = _now()
				var near := PackedStringArray()
				for c: Creature in main.creatures:
					if is_instance_valid(c) and c.global_position.distance_to(p.global_position) < 15.0:
						near.append("%s %.0f m %s at %s%s" % [c.kind, c.global_position.distance_to(p.global_position), Creature.State.keys()[c.state], c.global_position.snappedf(0.1), " IN THE ROOM" if main.base.breathable(c.global_position) else ""])
				_log("%6.0f s  hurt to %.0f (%.0f lost since last line) by \"%s\", o2 %.0f heat %.0f breathable %s, at %s, near: %s" % [_now(), p.vitals.health, lost, p.hurt_by, p.vitals.oxygen, p.vitals.heat, p.breathable, p.global_position, ", ".join(near)])
				lost = 0.0
		hp = p.vitals.health
	_log("%6.0f s  DEAD by %s" % [_now(), p.hurt_by if is_instance_valid(p) else "?"])
