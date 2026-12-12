## Run (not part of verify): godot --headless --path godot --fixed-fps 60 -- --check=../playtest/pt_queen
##   [--pt-runs=kit,kit,mace,swing,drill] [--pt-walk=0] [--pt-trace]
## Playtest round PT14: the first guardian. The moon is warmed to Blue Sky (the goal before "Defeat a guardian"),
## which wakes the Rift Queen and puts the beam over her lair. A pilot walks there from the pod the way a player
## would: it follows the lair's marker on the compass (move_forward and sprint held, facing it, jumping when it
## stops moving, the suit swapping in its canisters), and logs the walk. Then each run: a fresh pilot with that
## run's pack comes into the arena, eats, walks to the obelisk and presses E (the interact action), waits out the
## rite and fights with the real controls: light swings (_try_swing) at the queen or at a crawler on it, the
## guard raised (the block action's _guard_up) just before a strike lands, the boost dodge (the dodge action)
## out of a ring or lane it can't walk out of in time, running out of her painted rings and lanes, backing off
## to eat (the eat action) and heal when low. Packs: "kit" is what the recipes before the goal make (iron
## blade, hide suit, iron shield, rations and galley bread and roast, canisters), "mace" the level-2 copper
## mace instead of the blade, "swing" the kit but a player who only swings and eats, "drill" the starting pack
## alone (it dodges her strikes, having no shield to parry with). Logged per run: each phase's start, her
## strikes' and specials' wind-ups as measured and what they did, damage both ways by source, parries, dodges,
## time, death and what killed, the bot stuck, how far from the lair the fight went and how rough the arena's
## ground is; after the first kill the reward, the goal and the side goal "outhold_queen". All of it to
## /tmp/outhold-playtest/queen.txt. --fixed-fps 60 keeps every frame a 60th of a game second.
extends RefCounted

const KIT := {"hand_drill": 1, "iron_blade": 1, "hide_suit": 1, "iron_shield": 1, "ration": 2, "lichen_bread": 1, "lichen_roast": 1, "oxygen_canister": 4}
const FIGHT_CAP := 360.0
const WALK_CAP := 420.0

var main: Node
var tree: SceneTree
var p: VoidPlayer
var gen: TerrainGen
var altar: Altar
var out := PackedStringArray()
var start_pack := {}
var _msg := ""
var dt := 1.0 / 60.0
var walk_end := Vector3.INF


func run(m: Node) -> String:
	main = m
	tree = m.get_tree()
	gen = main.get("terrain_gen")
	DirAccess.make_dir_recursive_absolute("/tmp/outhold-playtest")
	for i in 1200:
		await tree.process_frame
		p = main.get("player")
		if p != null and p.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	await tree.create_timer(1.0).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dt = 1.0 / Engine.physics_ticks_per_second
	start_pack = p.inventory.duplicate()
	altar = (main.get("altars") as Dictionary).get("queen")
	if altar == null:
		return "no queen's lair on this seed"
	var save: SaveData = main.get("save")
	var pod: Vector3 = (main.get("pod") as Node3D).global_position
	out.append("seed %d, difficulty %s, damage_scale %.2f, start pack %s, mouse %s" % [save.world_seed, save.difficulty, p.damage_scale, start_pack, Input.mouse_mode])
	out.append("lair at %s, %.0f m from the pod, ground %.1f m (pod %.1f)" % [_v(altar.global_position), _flat(altar.global_position).distance_to(_flat(pod)), altar.global_position.y, pod.y])
	out.append("arena ground: %s" % _arena_ground())
	out.append_array(_ground_map())
	# The goal before hers is Blue Sky: the moon warmed there wakes her.
	save.goal = Goals.index("boss")
	main.set("planet", {"heat": 600.0, "pressure": 600.0, "oxygen": 300.0, "biomass": 0.0})
	var sky: Node = main.get("sky")
	sky.time = floorf(sky.time / SkyCycle.DAY_SECONDS) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.3
	for i in 90:
		await tree.physics_frame
		_watch_msg(0.0)
	out.append("woken: beam %s, compass marks %s, goal card \"%s\"" % [altar.is_awake(), _lair_marker() != null, str(main.hud.get("_raw_goal")).replace("\n", " / ")])
	if _arg("walk", "1") != "0":
		await _walk_there()
	var runs := _arg("runs", "kit,kit,mace,swing,drill").split(",")
	var first_win := true
	var summary := PackedStringArray()
	for i in runs.size():
		var r: Dictionary = await _fight(runs[i], i)
		summary.append("%-6s %s" % [runs[i], r.line])
		if r.won and first_win:
			first_win = false
			await _after_win()
	out.append("== summary")
	out.append_array(summary)
	_release()
	print("queen ", "\n queen ".join(out))
	var f := FileAccess.open("/tmp/outhold-playtest/queen.txt", FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	return ""


func _arg(key: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--pt-%s=" % key):
			return a.get_slice("=", 1)
	return fallback


func _v(v: Vector3) -> String:
	return "(%.0f, %.0f, %.0f)" % [v.x, v.y, v.z]


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _release() -> void:
	for a: String in ["move_forward", "move_back", "move_left", "move_right", "sprint", "jump"]:
		Input.action_release(a)


## Press and let go of an action through the input pipeline, as a key would.
func _tap(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)


## Walk the world direction `w` (flat, any length up to 1) whatever the camera faces.
func _steer(w: Vector3, sprint: bool) -> void:
	var local := Vector3(w.x, 0, w.z).rotated(Vector3.UP, -p.view_yaw)
	_release()
	if local.x > 0.05:
		Input.action_press("move_right", clampf(local.x, 0.0, 1.0))
	elif local.x < -0.05:
		Input.action_press("move_left", clampf(-local.x, 0.0, 1.0))
	if local.z > 0.05:
		Input.action_press("move_back", clampf(local.z, 0.0, 1.0))
	elif local.z < -0.05:
		Input.action_press("move_forward", clampf(-local.z, 0.0, 1.0))
	if sprint and w.length() > 0.1:
		Input.action_press("sprint")


func _look_at(at: Vector3) -> void:
	var cam: Camera3D = p.get("camera")
	var d := (at - cam.global_position).normalized()
	p.view_yaw = atan2(-d.x, -d.z)
	p.view_pitch = asin(clampf(d.y, -1.0, 1.0))


## The HUD's message line as it changes, with when (fight time `t`).
func _watch_msg(t: float) -> void:
	var lbl: Label = main.hud.get("_message")
	if lbl != null and lbl.text != _msg:
		_msg = lbl.text
		if _msg != "":
			out.append("  %6.1f s  HUD: %s" % [t, _msg])


func _lair_marker() -> Variant:
	for mk: Dictionary in (main.get("_compass_markers") as Array):
		if str(mk.label).begins_with(Bosses.DEFS.queen.name):
			return mk.at
	return null


## How rough the arena is: the spread of heights and the steepest 2 m step on rings round the lair.
func _arena_ground() -> String:
	var c := _flat(altar.global_position)
	var lo := INF
	var hi := -INF
	var steep := 0.0
	var steep_at := Vector2.ZERO
	var r := 4.0
	while r <= Bosses.ARENA:
		for i in 48:
			var a := TAU * i / 48.0
			var at := c + Vector2(cos(a), sin(a)) * r
			var h := gen.height(at.x, at.y)
			lo = minf(lo, h)
			hi = maxf(hi, h)
			var h2 := gen.height(at.x + cos(a) * 2.0, at.y + sin(a) * 2.0)
			var s := absf(h2 - h) / 2.0
			if s > steep:
				steep = s
				steep_at = at
		r += 4.0
	return "heights %.1f to %.1f m, steepest slope %.0f deg at %.0f m from the obelisk" % [lo, hi, rad_to_deg(atan(steep)), steep_at.distance_to(c)]


## The ground round the obelisk, a row of heights (m, relative to the obelisk's foot) every 4 m, north up,
## 48 m each way; "O" the obelisk.
func _ground_map() -> PackedStringArray:
	var rows := PackedStringArray(["ground round the obelisk (m above or below its foot, 4 m cells, -z up):"])
	var c := altar.global_position
	for j in range(-12, 13):
		var row := ""
		for i in range(-12, 13):
			if i == 0 and j == 0:
				row += "   O"
				continue
			var h := gen.height(c.x + i * 4.0, c.z + j * 4.0) - c.y
			row += "%4d" % roundi(h)
		rows.append(row)
	return rows


# --- The way there ---------------------------------------------------------------------------------------


## From the pod to the lair, following the compass marker. Logs time, distance, air, stuck.
func _walk_there() -> void:
	var pod: Vector3 = (main.get("pod") as Node3D).global_position
	p.global_position = pod + Vector3(4, 0.3, 4)
	p.global_position.y = gen.height(p.global_position.x, p.global_position.z) + 0.3
	p.inventory = KIT.duplicate()
	p.vitals = Vitals.new()
	for i in 40:
		await tree.physics_frame
	var t := 0.0
	var walked := 0.0
	var last := p.global_position
	var still := 0.0
	var stuck := 0
	var jumps := 0
	var hp := p.vitals.health
	var cans := Inventory.count(p.inventory, "oxygen_canister")
	var hurts := {}
	var fights := 0
	var aside := 0.0
	var closest := INF
	var arrived_t := -1.0
	var path := PackedStringArray()
	var route: Array[Vector3] = []
	var routed := false
	while t < WALK_CAP and not p.dead:
		var mk: Variant = _lair_marker()
		if mk == null:
			out.append("walk: the compass lost the lair's marker at %.0f s" % t)
			break
		var to := Vector3((mk as Vector2).x, 0, (mk as Vector2).y) - Vector3(p.global_position.x, 0, p.global_position.z)
		closest = minf(closest, to.length())
		if to.length() < Altar.REACH - 0.5:
			break
		if to.length() < 40.0 and arrived_t < 0.0:
			arrived_t = t
		if arrived_t >= 0.0 and t - arrived_t > 120.0:
			break
		var foe := _near_foe(4.0)
		if foe != null:
			fights += 1
			await _swat(foe)
			continue
		if to.length() < 40.0 and route.is_empty() and not routed:
			# Close: look over the ground and pick a way up a player could walk (no slope over 42 deg).
			routed = true
			route = _route(p.global_position, altar.global_position)
			out.append("walk: %.0f m off, %.0f m below the obelisk; a walkable way up: %s" % [to.length(), altar.global_position.y - p.global_position.y,
				("%d steps, %.0f m" % [route.size(), _route_len(route)]) if not route.is_empty() else "NONE"])
		while not route.is_empty() and _flat(p.global_position).distance_to(_flat(route[0])) < 1.5:
			route.remove_at(0)
		if not route.is_empty():
			to = Vector3(route[0].x - p.global_position.x, 0, route[0].z - p.global_position.z)
		var dir := to.normalized()
		if aside != 0.0:
			dir = dir.rotated(Vector3.UP, aside)
		p.view_yaw = atan2(-dir.x, -dir.z)
		p.view_pitch = -0.1
		_steer(Vector3(0, 0, 0) + dir, p.vitals.stamina > 25.0 or (p.sprinting and p.vitals.stamina > 2.0))
		await tree.physics_frame
		t += _gdt()
		_watch_msg(t)
		var step := _flat(p.global_position).distance_to(_flat(last))
		walked += step
		last = p.global_position
		still = still + dt if step < 0.02 else 0.0
		if aside != 0.0:
			aside = 0.0 if fmod(t, 2.0) < dt else aside
		if still > 0.6:
			stuck += 1
			still = 0.0
			Input.action_press("jump")
			jumps += 1
			await tree.physics_frame
			Input.action_release("jump")
			if stuck % 3 == 0:
				aside = 1.0 if (stuck / 3) % 2 == 0 else -1.0
		if p.vitals.health < hp - 0.01:
			var by := str(p.hurt_by)
			hurts[by] = float(hurts.get(by, 0.0)) + hp - p.vitals.health
		hp = p.vitals.health
		if arrived_t >= 0.0 and fmod(t, 5.0) < dt:
			path.append("%.0f m off at %.0f m high" % [to.length(), p.global_position.y])
	_release()
	if arrived_t >= 0.0:
		out.append("walk, the last 40 m (every 5 s): %s" % ", ".join(path))
	walk_end = p.global_position
	var left := _flat(p.global_position).distance_to(_flat(altar.global_position))
	out.append("walk: %s in %.0f s, walked %.0f m (straight line %.0f), %d times stuck, %d fights on the way, o2 %.0f, canisters used %d, hp %.0f, hurt %s" % [
		"AT THE OBELISK" if left < Altar.REACH else ("DIED" if p.dead else "DIDN'T REACH THE OBELISK (%.0f m off, closest %.0f, %.0f m below it)" % [left, closest, altar.global_position.y - p.global_position.y]), t, walked,
		_flat(pod).distance_to(_flat(altar.global_position)), stuck, fights, p.vitals.oxygen, cans - Inventory.count(p.inventory, "oxygen_canister"), p.vitals.health, hurts])


## A walkable way from `from` to `to` over a 2 m grid round `to` (60 m each way): cells steeper than 42 deg
## to a neighbour are walls. Waypoints, or [] if there's none.
func _route(from: Vector3, to: Vector3) -> Array[Vector3]:
	var cell := 2.0
	var n := 60
	var g := AStarGrid2D.new()
	g.region = Rect2i(-n, -n, n * 2 + 1, n * 2 + 1)
	g.cell_size = Vector2.ONE
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	var h := func(i: int, j: int) -> float: return gen.height(to.x + i * cell, to.z + j * cell)
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var here: float = h.call(i, j)
			var steep := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
				if absf(float(h.call(i + d.x, j + d.y)) - here) / cell > tan(deg_to_rad(42.0)):
					steep = true
			if steep and Vector2(i, j).length() > 1.5:
				g.set_point_solid(Vector2i(i, j))
	var a := Vector2i(clampi(roundi((from.x - to.x) / cell), -n, n), clampi(roundi((from.z - to.z) / cell), -n, n))
	g.set_point_solid(a, false)
	var ids := g.get_id_path(a, Vector2i.ZERO)
	var out: Array[Vector3] = []
	for id: Vector2i in ids:
		var x := to.x + id.x * cell
		var z := to.z + id.y * cell
		out.append(Vector3(x, gen.height(x, z), z))
	return out


func _route_len(r: Array[Vector3]) -> float:
	var l := 0.0
	for i in range(1, r.size()):
		l += _flat(r[i]).distance_to(_flat(r[i - 1]))
	return l


## The nearest living, non-passive creature within `r` m (the boss left out), or null.
func _near_foe(r: float) -> Creature:
	var best: Creature = null
	for c: Creature in (main.get("creatures") as Array):
		if not is_instance_valid(c) or c.state == Creature.State.DEAD or c.def.get("passive", false) or c.def.get("boss", false):
			continue
		var d := _flat(c.global_position).distance_to(_flat(p.global_position))
		if d < r and (best == null or d < _flat(best.global_position).distance_to(_flat(p.global_position))):
			best = c
	return best


## On the way: swing at whatever came at the pilot until it's dead or gone.
func _swat(c: Creature) -> void:
	var t := 0.0
	while is_instance_valid(c) and c.state != Creature.State.DEAD and t < 30.0 and not p.dead:
		_release()
		_look_at(c.global_position + Vector3(0, 0.4, 0))
		var d := _flat(c.global_position).distance_to(_flat(p.global_position))
		if d > 6.0:
			break
		if d > 2.6:
			Input.action_press("move_forward")
		elif float(p.get("_swing_cooldown")) <= 0.0:
			p.call("_try_swing")
		await tree.physics_frame
		t += _gdt()
	_release()


# --- The fight -------------------------------------------------------------------------------------------


func _brain() -> BossBrain:
	for n in main.get_children():
		if n is BossBrain and not n.is_queued_for_deletion():
			return n
	return null


## The lair as at the start of a run: no queen, no brain, her beam up, the arena empty, a fresh pilot with
## `pack` 20 m out from the obelisk, by day.
func _reset(pack: Dictionary) -> void:
	_release()
	while p.dead:
		await tree.process_frame
	var q: Variant = main.get("boss")
	if q != null and is_instance_valid(q):
		(q as Node).queue_free()
	var b := _brain()
	if b != null:
		b.queue_free()
	main.set("boss", null)
	main.set("rite_boss", "")
	(main.get("defeated") as Dictionary).erase("queen")
	altar.wake()
	for c: Creature in (main.get("creatures") as Array).duplicate():
		if is_instance_valid(c) and c.global_position.distance_to(altar.global_position) < 120.0:
			c.queue_free()
	var sky: Node = main.get("sky")
	sky.time = floorf(sky.time / SkyCycle.DAY_SECONDS) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 1.3
	# Where the walk from the pod ended, or without one, on the obelisk's own ground 8 m out.
	var at := walk_end
	if at == Vector3.INF:
		at = altar.global_position + Vector3(8, 0, 0)
		for i in 16:
			var a := TAU * i / 16.0
			var c := altar.global_position + Vector3(cos(a), 0, sin(a)) * 8.0
			if absf(gen.height(c.x, c.z) - altar.global_position.y) < 0.8:
				at = c
				break
	p.global_position = Vector3(at.x, gen.height(at.x, at.z) + 0.3, at.z)
	p.velocity = Vector3.ZERO
	p.vitals = Vitals.new()
	p.inventory = pack.duplicate()
	p.meals = {}
	p.condition = {}
	p.levels = {}
	p.trauma = Hardship.none()
	p.set("_guard_up", -1.0)
	for i in 60:
		await tree.physics_frame
		p.vitals.health = p.vitals.max_health
		p.hurt_by = ""
		if OS.get_cmdline_user_args().has("--pt-trace") and i % 10 == 0:
			print("trace reset %d hp %.1f o2 %.1f by %s at %s floor %s" % [i, p.vitals.health, p.vitals.oxygen, p.hurt_by, _v(p.global_position), p.is_on_floor()])


func _fight(gear: String, n: int) -> Dictionary:
	var pack: Dictionary = KIT.duplicate()
	if gear == "drill":
		# The starting pack and the canisters anyone this far from the pod carries (ice, in the suit): no
		# weapon, shield, armour or food.
		pack = Inventory.merge(start_pack, {"oxygen_canister": 4})
	if gear == "mace":
		pack.erase("iron_blade")
		pack["copper_mace"] = 1
	var skilled := gear != "swing"
	out.append("== run %d: %s, pack %s" % [n + 1, gear, pack])
	await _reset(pack)
	# Ready: two meals before going in, the third kept for backing off.
	var ate := PackedStringArray()
	for i in 2:
		var had := p.meals.size()
		_tap("eat")
		await tree.physics_frame
		if p.meals.size() > had:
			ate.append(p.meals.keys()[-1])
	# And waits for the meals to heal it up to their new most, as a player readying would (a minute at most).
	var wait := 0.0
	while not p.meals.is_empty() and wait < 60.0 and p.vitals.health < p.vitals.max_health - 1.0:
		await tree.physics_frame
		wait += dt
	out.append("  ate %s before, waited %.0f s: hp %.0f/%.0f, stamina %.0f" % [ate, wait, p.vitals.health, p.vitals.max_health, p.vitals.max_stamina])
	# To the obelisk, and E.
	var t := 0.0
	while _flat(p.global_position).distance_to(_flat(altar.global_position)) > Altar.REACH - 0.5 and t < 30.0:
		var to := altar.global_position - p.global_position
		p.view_yaw = atan2(-to.x, -to.z)
		_steer(Vector3(to.x, 0, to.z).normalized(), false)
		await tree.physics_frame
		t += _gdt()
	_release()
	_tap("interact")
	await tree.physics_frame
	if main.get("rite_boss") != "queen":
		out.append("  E at the obelisk started no rite (%.1f m off, HUD \"%s\")" % [_flat(p.global_position).distance_to(_flat(altar.global_position)), (main.hud.get("_message") as Label).text])
		return {"won": false, "line": "NO RITE"}
	t = 0.0
	while main.get("boss") == null and t < 10.0:
		await tree.physics_frame
		t += _gdt()
		_watch_msg(t - 10.0)
	var q: Creature = main.get("boss")
	if q == null:
		return {"won": false, "line": "NO QUEEN"}
	out.append("  rite %.1f s; she rose %.1f m from the pilot" % [t, _flat(q.global_position).distance_to(_flat(p.global_position))])
	return await _battle(q, gear, skilled)


func _battle(q: Creature, gear: String, skilled: bool) -> Dictionary:
	var brain := _brain()
	var shield := Gear.block_power(p.inventory, {}) > 0.0
	var lair := _flat(altar.global_position)
	var t := 0.0
	var hp := p.vitals.health
	var qhp := q.hp
	var hurts := {}
	var dealt := {"queen": 0.0, "crawler": 0.0}
	var phase := 0
	var phase_t := [0.0, -1.0, -1.0]
	var guard_t := -1.0
	var guards := 0
	var parried := 0
	var blocked := 0
	var dodges := 0
	var swings := 0
	var backing := false
	var tired := false
	var ate_mid := ""
	var still := 0.0
	var stuck := 0
	var last := p.global_position
	var far := 0.0
	var at_edge := 0.0
	var q_state := q.state
	var wind_t := 0.0
	var winds := {}
	var strikes := 0
	var strikes_hit := 0
	var spec := ""
	var spec_prev := ""
	var spec_log := {}
	var spec_hit := {}
	var last_by := ""
	var crawlers := 0
	var seen := {}
	var low := 9999.0
	var cut_short := 0
	var dodge_fail := 0
	var fall_from := -INF
	var dodge_log := PackedStringArray()
	var gap_after_special := -1.0
	var gaps: Array[float] = []
	var trace := OS.get_cmdline_user_args().has("--pt-trace")
	var stuck_at := Vector3.INF
	var side_t := 0.0
	while t < FIGHT_CAP and not p.dead and is_instance_valid(q) and q.state != Creature.State.DEAD:
		if brain == null or not is_instance_valid(brain):
			brain = _brain()
		var me := _flat(p.global_position)
		var qd := _flat(q.global_position).distance_to(me)
		spec = String(brain.get("_special")) if brain != null else ""
		var a: Dictionary = brain.get("_a") if brain != null else {}
		var st := float(brain.get("_t")) if brain != null else 0.0
		var move := Vector3.ZERO
		var sprint := false
		var want_dodge := false
		var swing_at: Creature = null
		_release()
		# Count her brood.
		for c: Creature in (main.get("creatures") as Array):
			if is_instance_valid(c) and c.kind == "crawler" and not seen.has(c):
				seen[c] = true
				crawlers += 1
		var threat := ""
		if spec != "" and st < float(a.get("telegraph", 0.0)) + 0.5 and skilled:
			var tele := float(a.telegraph)
			var left := tele - st
			match spec:
				"slam", "quake":
					var c := _flat(brain.get("_aim"))
					var r := float(a.radius)
					if c.distance_to(me) < r + 1.0 and left > -0.05:
						threat = spec
						var away := me - c
						if away.length() < 0.1:
							away = me - _flat(q.global_position)
						away = away.normalized()
						move = Vector3(away.x, 0, away.y)
						sprint = true
						if left < 0.15 and c.distance_to(me) < r + 0.3:
							want_dodge = true
				"charge":
					var from := _flat(brain.get("_from"))
					var dir3: Vector3 = brain.get("_dir")
					var dir := Vector2(dir3.x, dir3.z)
					var side := Vector2(-dir.y, dir.x)
					var off := (me - from).dot(side)
					var along := (me - from).dot(dir)
					if absf(off) < float(a.width) * 0.5 + 2.0 and along > -2.0 and along < float(a.length) + 2.0:
						threat = spec
						var s := side * (1.0 if off >= 0.0 else -1.0)
						move = Vector3(s.x, 0, s.y)
						sprint = true
						var qa := _flat(q.global_position)
						if left < 0.0 and (me - qa).dot(dir) > 0.0 and (me - qa).length() < 6.0:
							want_dodge = true
		# Her own strike, or a crawler's, about to land.
		var striker: Creature = null
		if threat == "":
			for c: Creature in (main.get("creatures") as Array):
				if not is_instance_valid(c) or c.state != Creature.State.WINDUP:
					continue
				var left := float(c.def.windup) - float(c.get("_state_time"))
				var near := _flat(c.global_position).distance_to(me) < float(c.def.reach) * Creatures.STRIKE_REACH + 1.5 + float(c.def.size) * 0.3
				if near and left <= 0.2:
					striker = c
		if skilled and striker != null and guard_t < 0.0:
			var left := float(striker.def.windup) - float(striker.get("_state_time"))
			if shield and left <= VoidCombat.PARRY_WINDOW * 0.5:
				guard_t = 0.0
				p.set("_guard_up", 0.0)
				guards += 1
			elif not shield and left <= 0.15:
				want_dodge = true
				Input.action_press("move_back")
		if guard_t >= 0.0:
			guard_t += _gdt()
			if guard_t > 0.4:
				guard_t = -1.0
				p.set("_guard_up", -1.0)
		var maxhp := p.vitals.max_health
		if p.vitals.health < maxhp * 0.4:
			backing = skilled
		elif p.vitals.health > maxhp * 0.75:
			backing = false
		if p.vitals.stamina < 12.0:
			tired = skilled
		elif p.vitals.stamina > 50.0:
			tired = false
		if p.vitals.health < maxhp * 0.4 and Food.pick(p.inventory, p.meals) != "" and (not skilled or qd > 8.0):
			var before := p.meals.size()
			_tap("eat")
			await tree.physics_frame
			t += _gdt()
			if p.meals.size() > before:
				ate_mid = "%s at %.0f s (hp %.0f)" % [p.meals.keys()[-1], t, p.vitals.health]
		if want_dodge and p.get("_dodge_time") < 0.0:
			_steer(move if move != Vector3.ZERO else Vector3.ZERO, false)
			if move == Vector3.ZERO:
				Input.action_press("move_back")
			# The dodge action's own call (player._unhandled_input wants a captured mouse, which a headless run
			# hasn't got).
			p.call("_cancel_charge")
			var went := p.try_dodge()
			if went:
				dodges += 1
			else:
				dodge_fail += 1
			await tree.physics_frame
			t += _gdt()
			var dd: Vector3 = p.get("_dodge_dir")
			var end := p.global_position + dd * VoidCombat.DODGE_DISTANCE
			if went:
				dodge_log.append("%.1f s %s, ground drop over the skid %.1f m" % [t, threat if threat != "" else "strike", gen.height(p.global_position.x, p.global_position.z) - gen.height(end.x, end.z)])
		elif guard_t >= 0.0:
			_look_at(q.global_position + Vector3(0, 1.2, 0))
		elif threat != "":
			_look_at(q.global_position + Vector3(0, 1.2, 0))
			_steer(move, sprint)
		elif backing or tired:
			# Away from her, staying in the arena: round the edge when near it.
			_look_at(q.global_position + Vector3(0, 1.2, 0))
			var away := (me - _flat(q.global_position)).normalized()
			var from_lair := me - lair
			if from_lair.length() > Bosses.ARENA - 12.0 and away.dot(from_lair.normalized()) > 0.0:
				var tan := Vector2(-from_lair.y, from_lair.x).normalized()
				away = tan if tan.dot(away) > 0.0 else -tan
			if side_t > 0.0:
				side_t -= _gdt()
				away = Vector2(-away.y, away.x)
			_steer(Vector3(away.x, 0, away.y), qd < 12.0 and p.vitals.stamina > 5.0)
		else:
			# Fight: a crawler at the pilot first, else her.
			var target: Creature = q
			for c: Creature in (main.get("creatures") as Array):
				if is_instance_valid(c) and c.kind == "crawler" and c.state != Creature.State.DEAD and c.state != Creature.State.BURROW \
						and _flat(c.global_position).distance_to(me) < 3.5:
					target = c
			_look_at(target.global_position + Vector3(0, 0.4 * float(target.def.size), 0))
			var reach := float(main.get_script().get_script_constant_map()["MELEE_RANGE"]) + float(target.def.size) * 0.5
			var d := _flat(target.global_position).distance_to(me)
			if d > reach - 0.4:
				Input.action_press("move_forward")
				if d > 6.0 and p.vitals.stamina > 30.0:
					Input.action_press("sprint")
			elif float(p.get("_swing_cooldown")) <= 0.0 and p.vitals.stamina >= 6.0:
				p.call("_try_swing")
				swings += 1
		await tree.physics_frame
		t += _gdt()
		_watch_msg(t)
		# What happened this frame.
		var ph := Bosses.phase("queen", q.hp / maxf(q.max_hp, 1.0)) if q.state != Creature.State.DEAD else phase
		if ph > phase:
			phase = ph
			phase_t[ph] = t
			out.append("  %6.1f s  PHASE %d (queen hp %.0f), pilot hp %.0f/%.0f" % [t, ph + 1, q.hp, p.vitals.health, p.vitals.max_health])
		if q.state != q_state:
			if q_state == Creature.State.WINDUP:
				# Only wind-ups that ran their course: a stagger from the pilot's blows cuts one short.
				if wind_t >= float(q.def.windup) - 0.05:
					var w := winds.get(phase, []) as Array
					w.append(wind_t)
					winds[phase] = w
				else:
					cut_short += 1
			if q.state == Creature.State.WINDUP:
				wind_t = 0.0
				strikes += 1
			q_state = q.state
		if q.state == Creature.State.WINDUP:
			wind_t += _gdt()
		if spec != spec_prev:
			if spec != "":
				var key := "%s/p%d" % [spec, phase + 1]
				spec_log[key] = int(spec_log.get(key, 0)) + 1
				if trace:
					print("trace %.1f special %s at %.1f m" % [t, spec, qd])
			else:
				gap_after_special = 0.0
		if gap_after_special >= 0.0:
			gap_after_special += dt
			if q.state == Creature.State.WINDUP:
				gaps.append(gap_after_special)
				gap_after_special = -1.0
			elif gap_after_special > 6.0:
				gap_after_special = -1.0
		if p.vitals.health < hp - 0.01:
			var by := str(p.hurt_by)
			if by == "":
				by = last_by
			last_by = by
			var what := by
			if by == "air" or by == "cold":
				# The suit's own slow losses are summed, not listed; a blow in the same frame isn't theirs.
				if hp - p.vitals.health > 2.0:
					what = "queen strike" if q.state == Creature.State.RECOVER else by
			if by == "queen":
				what = "queen " + (spec_prev if spec_prev != "" else spec) if (spec_prev != "" or spec != "") else "queen strike"
				if what == "queen strike":
					strikes_hit += 1
			hurts[what] = float(hurts.get(what, 0.0)) + hp - p.vitals.health
			if trace or (what != "queen strike" and hp - p.vitals.health >= 1.0):
				out.append("  %6.1f s  hurt %.0f by %s (hp %.0f/%.0f, guard %s, dodging %s, at %s, %.0f m from the obelisk, slope %.0f deg, fell %.1f m)" % [t, hp - p.vitals.health, what, p.vitals.health, p.vitals.max_health, guard_t >= 0.0, p.dodging(), _v(p.global_position), _flat(p.global_position).distance_to(lair), _slope_at(p.global_position), fall_from - p.global_position.y if fall_from > -INF else 0.0])
			if what.begins_with("queen ") and what != "queen strike":
				spec_hit[what] = int(spec_hit.get(what, 0)) + 1
		hp = p.vitals.health
		low = minf(low, hp)
		if p.is_on_floor():
			fall_from = -INF
		else:
			fall_from = maxf(fall_from, p.global_position.y)
		if is_instance_valid(q) and q.hp < qhp:
			dealt.queen += qhp - q.hp
		qhp = q.hp if is_instance_valid(q) else 0.0
		spec_prev = spec
		var moving := Input.is_action_pressed("move_forward") or Input.is_action_pressed("move_back") or Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right")
		var step := _flat(p.global_position).distance_to(_flat(last))
		last = p.global_position
		still = still + dt if moving and step < 0.01 else 0.0
		if still > 0.8:
			stuck += 1
			still = 0.0
			# Logged once a spot (a streak of stucks at one place is one line), with what the bot was doing and
			# whether a walkable way (no slope over 42 deg) leads from there back up to the obelisk.
			if stuck_at.distance_to(p.global_position) > 2.0:
				stuck_at = p.global_position
				var way := _route(p.global_position, altar.global_position)
				out.append("  %6.1f s  STUCK at %s, %.0f m from the obelisk, %.0f m below it, slope here %.0f deg, %s, her %.0f m off; a walkable way up: %s" % [t, _v(p.global_position), _flat(p.global_position).distance_to(lair), altar.global_position.y - p.global_position.y, _slope_at(p.global_position),
					"backing off" if backing else "tired" if tired else ("threat " + threat) if threat != "" else "fighting", qd, ("%.0f m" % _route_len(way)) if not way.is_empty() else "NONE"])
			Input.action_press("jump")
			if backing or tired:
				# Pressed against a wall while backing off: a player turns along it.
				side_t = 1.5
		var fl := _flat(p.global_position).distance_to(lair)
		far = maxf(far, fl)
		if fl > Bosses.ARENA - 4.0:
			at_edge += dt
	_release()
	p.set("_guard_up", -1.0)
	# Parries and blocks, from the game's own count of what the guard did (stagger after a guard).
	var won := is_instance_valid(q) and q.state == Creature.State.DEAD and not p.dead
	var killed_by := ""
	if p.dead:
		killed_by = last_by
	var wind_line := PackedStringArray()
	for ph: int in winds:
		var w: Array = winds[ph]
		var lo := 99.0
		var hi := 0.0
		for x: float in w:
			lo = minf(lo, x)
			hi = maxf(hi, x)
		wind_line.append("p%d %d x %.2f-%.2f s" % [ph + 1, w.size(), lo, hi])
	var gap_lo := 99.0
	for g in gaps:
		gap_lo = minf(gap_lo, g)
	var why := ("WON in %.0f s" % t) if won else ("DIED at %.0f s (last hurt: %s)" % [t, killed_by]) if p.dead else ("TIMEOUT %.0f s" % t)
	var line := "%-30s phases at %s  dealt %.0f to her (%.0f left)  swings %d  guards %d  dodges %d (%d refused)  hp low %.0f  hurt %s  her strikes %d (landed %d)  wind-ups %s (%d cut short)  dodges: %s  specials %s (landed %s)  crawlers %d  ate mid-fight %s  stuck %d  furthest %.0f m from the obelisk, %.0f s at the arena's edge  strike after a special within %.2f s (%d times)" % [
		why, phase_t, dealt.queen, maxf(q.hp, 0.0) if is_instance_valid(q) else 0.0, swings, guards, dodges, dodge_fail, low, _fmt(hurts), strikes, strikes_hit, ", ".join(wind_line), cut_short, "; ".join(dodge_log),
		spec_log, spec_hit, crawlers, ate_mid if ate_mid != "" else "-", stuck, far, at_edge, gap_lo, gaps.size()]
	out.append("  " + line)
	print("queen run %s %s" % [gear, line])
	if p.dead:
		await _after_death(q)
	return {"won": won, "line": line}


## The game time a physics frame stands for now (a hit-stop slows it).
func _gdt() -> float:
	return dt * Engine.time_scale


func _slope_at(at: Vector3) -> float:
	var h := gen.height(at.x, at.z)
	var gx := gen.height(at.x + 1.0, at.z) - h
	var gz := gen.height(at.x, at.z + 1.0) - h
	return rad_to_deg(atan(Vector2(gx, gz).length()))


func _fmt(d: Dictionary) -> String:
	var parts := PackedStringArray()
	for k: String in d:
		parts.append("%s %.0f" % [k, d[k]])
	return "{" + ", ".join(parts) + "}"


## The pilot fell: where it wakes, and what the queen does with no one in her arena.
func _after_death(q: Creature) -> void:
	var t := 0.0
	var hp0 := q.hp if is_instance_valid(q) else 0.0
	while t < 20.0:
		await tree.physics_frame
		t += _gdt()
		_watch_msg(t)
	var lair := _flat(altar.global_position)
	out.append("  after the fall: pilot %.0f m from the obelisk (pod %.0f m), queen hp %.0f -> %s, %s m from her lair, boss bar %s" % [
		_flat(p.global_position).distance_to(lair), _flat((main.get("pod") as Node3D).global_position).distance_to(lair), hp0,
		("%.0f" % q.hp) if is_instance_valid(q) else "gone", ("%.0f" % _flat(q.global_position).distance_to(lair)) if is_instance_valid(q) else "-",
		(main.hud.get("_boss_box") as Control).visible])


## After the first kill: the drop, the goal, the side goal, the lair.
func _after_win() -> void:
	var save: SaveData = main.get("save")
	var before := p.inventory.duplicate()
	var t := 0.0
	while t < 4.0:
		await tree.physics_frame
		t += _gdt()
		_watch_msg(t)
	out.append("  after the kill: gland %d, chitin %d, steel %d, canisters %d (was %d); goal now \"%s\"; sides %s; beam %s; map label %s; defeated %s" % [
		Inventory.count(p.inventory, "queen_gland"), Inventory.count(p.inventory, "chitin"), Inventory.count(p.inventory, "steel"),
		Inventory.count(p.inventory, "oxygen_canister"), Inventory.count(before, "oxygen_canister"),
		Goals.LIST[save.goal][1] if save.goal < Goals.LIST.size() else "-", save.sides, altar.is_awake(), _map_label(), (main.get("defeated") as Dictionary).keys()])
	var plasma: Variant = Recipes.make("plasma_drill", Inventory.merge(p.inventory, {"iron_ingot": 6, "copper_ingot": 3, "circuit": 1}), ["fabricator", "tool_rack"])
	out.append("  plasma drill makeable with the gland (+ingots and a circuit): %s" % (plasma != null))
	# E at the cold lair.
	var to := altar.global_position - p.global_position
	var at := altar.global_position - Vector3(to.x, 0, to.z).normalized() * 3.0
	p.global_position = Vector3(at.x, gen.height(at.x, at.z) + 0.3, at.z)
	for i in 10:
		await tree.physics_frame
	_tap("interact")
	await tree.physics_frame
	out.append("  E at the cold lair: \"%s\", rite %s" % [(main.hud.get("_message") as Label).text, main.get("rite_boss")])


func _map_label() -> String:
	for mk: Dictionary in main.call("_map_markers"):
		if str(mk.label).begins_with(Bosses.DEFS.queen.name):
			return str(mk.label)
	return "-"
