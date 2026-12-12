## Run (not part of verify): cd godot && godot --headless --path . -- --check=../playtest/pt_worlds
## (all five, about 25 minutes), or one world per process, in parallel, with `-- --only=<tag>` (cinder, rime,
## verdance, shard_belt, verdance+filter): each writes /tmp/outhold-playtest/worlds_<tag>.txt.
## Playtest round PT15, kitted landings: PT6 found a fresh pilot dead in about two minutes on Cinder, Rime,
## Verdance and the Shard Belt. This plays a prepared player instead. It flies to each world with the kit a
## player can have made by the time the ship flies (the guardian beaten, so a plasma drill and a level-2
## fabricator: a plated suit, a heater coil, cold wards, ten canisters, suit patches, a fabricator kit and
## the stone, ingots and ice for a 2 by 2 room with an oxygen generator, plus a heater where heaters help),
## sets the ship down 3 m over the ground, steps out and plays ten game minutes there with the real
## controls: fits the module, drinks a ward, sets down the fabricator, builds the room through the real
## place op (paying for each piece), then mines what the world is known for, walking home to the room
## through its airlock when the air or the suit's gauge runs low. Verdance is played twice, the second time
## with the spore filter (which needs Verdance's own biofibre and resin, so a first trip can't bring it).
## Logged per world, to /tmp/outhold-playtest/worlds.txt: what the system map and the arrival say before
## the landing, each hint as it is told and how far the gauge had fallen by then, every hurt and its
## cause, each trip out (how long the air and the gauge lasted), what was mined, the lowest health, deaths.
## Bot rules, so its numbers are a player's: it turns home on the suit's own air (the canisters are the
## spare, not the plan), walks round the room rather than through it, skips a node it can't get to, and
## builds the room on the flattest ground near the landing.
extends RefCounted

## Game minutes played on each world.
const STAY := 600.0
const SPEED := 4.0
## Each world from the hour where its gauge bites hardest (`at`, a share of the day): Cinder in the morning
## (its sun), Rime and the Belt at dusk (their nights), Verdance any time.
const RUNS := [
	{"body": "cinder", "at": 0.3, "module": "heater_coil", "heater": false, "mine": ["sulphur", "copper"]},
	{"body": "rime", "at": 0.72, "module": "heater_coil", "heater": true, "mine": ["aluminium", "crystal", "ice"]},
	{"body": "verdance", "at": 0.4, "module": "", "heater": false, "mine": ["fungus", "resin"]},
	{"body": "shard_belt", "at": 0.72, "module": "heater_coil", "heater": true, "mine": ["nickel", "helium"]},
	# Last: back to Verdance, where the first run's room still stands.
	{"body": "verdance", "at": 0.4, "module": "spore_filter", "heater": false, "mine": ["fungus", "resin"], "tag": "verdance+filter"},
]
## What the prepared pilot carries off the ship.
const KIT := {"plasma_drill": 1, "iron_blade": 1, "plated_suit": 1, "oxygen_canister": 10, "suit_patch": 4,
	"fabricator_kit": 1, "cold_ward": 2, "heater_coil": 1, "stone": 70, "iron_ingot": 16, "copper_ingot": 6,
	"glass": 2, "ice": 12, "ration": 4, "plate": 2, "wire": 4}

var out := PackedStringArray()
var tree: SceneTree
var main: Node
var p: VoidPlayer
var t0 := 0.0
var run_tag := ""
## The room's cells' origin and the spot inside it; the airlock's outside and inside.
var room_in := Vector3.ZERO
var door_out := Vector3.ZERO
var has_room := false
var stuck := 0
var hurts := {}
var min_hp := 100.0
var told_at := {}
var mined := {}
var trips := 0
var watching := false
## Nodes the bot couldn't reach, skipped after.
var unreachable := []
## The room's ground rectangle (flat), walked round.
var room_rect := Rect2()
var report := "/tmp/outhold-playtest/worlds.txt"


func run(m: Node) -> String:
	tree = m.get_tree()
	DirAccess.make_dir_recursive_absolute("/tmp/outhold-playtest")
	await _awake()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var only := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
			report = "/tmp/outhold-playtest/worlds_%s.txt" % only
	for r: Dictionary in RUNS:
		if only != "" and r.get("tag", r.body) != only:
			continue
		await _play(r)
		_write()
	Engine.time_scale = 1.0
	_release()
	print("worlds ", "\n worlds ".join(out))
	return ""


## The report so far, written after every world so a run cut short still leaves one.
func _write() -> void:
	var f := FileAccess.open(report, FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()


func _play(r: Dictionary) -> void:
	var body: String = r.body
	run_tag = r.get("tag", body)
	await _fly(body)
	main = tree.current_scene
	p = main.get("player")
	var sky: Node = main.get("sky")
	var save: SaveData = main.get("save")
	# The hour the gauge bites hardest.
	sky.time = (floorf(sky.time / SkyCycle.DAY_SECONDS) + 1.0 + float(r.at)) * SkyCycle.DAY_SECONDS
	# A fresh pilot each world (PT6: a death on one carries into the next one's start), with the kit.
	p.vitals = Vitals.new()
	p.stims = {}
	p.inventory = KIT.duplicate()
	if r.module == "spore_filter":
		p.inventory["spore_filter"] = 1
	p.module = ""
	p.trauma = Hardship.none()
	hurts = {}
	min_hp = 100.0
	told_at = {}
	mined = {}
	trips = 0
	stuck = 0
	unreachable = []
	has_room = false
	var rule: Dictionary = Cold.BODY[body]
	out.append("")
	out.append("== %s (gauge %s), landed at %.2f of the day, daylight %.2f" % [run_tag, rule.gauge, fmod(sky.time, SkyCycle.DAY_SECONDS) / SkyCycle.DAY_SECONDS, sky.call("daylight")])
	out.append("  told before the flight (system map): %s | %s" % [SolarSystem.BODIES[body].blurb, SolarSystem.highlights(body)])
	out.append("  pod (air, warmth) %.0f m from the landing" % _flat(p.global_position).distance_to(_flat((main.get("pod") as Node3D).global_position)))
	for t: String in save.told:
		told_at[t] = -1.0
	t0 = sky.time
	Engine.time_scale = SPEED
	watching = true
	_watch()
	# Fit the module and drink a ward: what the hints and the item names point a careful player to.
	if r.module != "":
		main.call("_on_fit", r.module)
	main.call("_on_drink", "cold_ward")
	for i in 3:
		await tree.process_frame
	out.append("  %5.0f s  fitted %s, drank a cold ward; drain now %.3f/s (with no kit %.3f/s), air drain %.2f/s" % [_now(), r.module if r.module != "" else "nothing", float(p.get("chill")), Cold.chill(sky.call("daylight"), 0.0, body, 0.0), p.vitals.drain(false)])
	await _set_up(r)
	var ward_left := 1
	while _now() < STAY and not p.dead:
		await _fight()
		_patch()
		if not p.stims.has("cold_ward") and ward_left > 0:
			ward_left -= 1
			main.call("_on_drink", "cold_ward")
			out.append("  %5.0f s  the ward ran out; drank the second" % _now())
		if _low() != "":
			await _go_home(_low())
			continue
		var node := _nearest(r.mine)
		if node == null:
			out.append("  %5.0f s  nothing of %s within reach of the room" % [_now(), r.mine])
			await _wait_out(30.0)
			continue
		await _mine_trip(node)
	watching = false
	Engine.time_scale = 1.0
	_release()
	var death := ""
	if p.dead:
		death = "DEAD at %.0f s (%s)" % [_now(), death_said]
	out.append("  -- %s after %.0f s: hp %.0f (lowest %.0f), o2 %.0f, %s %.0f, canisters left %d, trips home %d, stuck %d" % [death if death != "" else "alive", _now(), p.vitals.health, min_hp, p.vitals.oxygen, rule.gauge, p.vitals.heat, Inventory.count(p.inventory, "oxygen_canister"), trips, stuck])
	out.append("     hurt by: %s; mined %s" % [hurts, mined])
	if p.dead:
		for i in 900:
			await tree.process_frame
			if not p.dead:
				break


## Set down the fabricator, then the room (and a heater by its door where heaters help), paying for each
## piece and placing it through the real op. The room stands at the same cells on every visit, 8 m east of
## where the ship arrives, its airlock facing the ship.
func _set_up(r: Dictionary) -> void:
	var gen: TerrainGen = main.get("terrain_gen")
	# Near where the ship arrives (Main.travel), on the flattest solid ground within 20 m, as a player picks
	# a spot: the same cells on a second visit.
	var c := _flat_site(gen)
	var at := VoidBuild.cell_centre(c)
	room_rect = Rect2(c.x * VoidBuild.CELL, c.y * VoidBuild.CELL, 2.0 * VoidBuild.CELL, 2.0 * VoidBuild.CELL)
	await _walk_to(Vector3(at.x - 4.0, 0, at.y - 4.0), 1.0, 20.0)
	# Put the fabricator down off the path to the airlock, as a player would: facing away from the room.
	p.view_yaw = 0.0
	await tree.physics_frame
	main.call("_on_place", "fabricator_kit")
	var pieces := []
	for dx in 2:
		for dz in 2:
			pieces.append(["cell:%d:%d" % [c.x + dx, c.y + dz], "floor"])
			pieces.append(["roof:%d:%d" % [c.x + dx, c.y + dz], "roof"])
		pieces.append(["h:%d:%d" % [c.x + dx, c.y], "wall"])
		pieces.append(["h:%d:%d" % [c.x + dx, c.y + 2], "wall"])
	pieces.append(["v:%d:%d" % [c.x + 2, c.y], "wall"])
	pieces.append(["v:%d:%d" % [c.x + 2, c.y + 1], "wall"])
	pieces.append(["v:%d:%d" % [c.x, c.y], "wall"])
	pieces.append(["v:%d:%d" % [c.x, c.y + 1], "airlock"])
	pieces.append(["device:%d:%d" % [c.x + 1, c.y], "o2_generator"])
	if r.heater:
		pieces.append(["device:%d:%d" % [c.x - 2, c.y + 1], "heater"])
	var base: Node = main.get("base")
	var refused := PackedStringArray()
	var standing := 0
	var placed := 0
	for k: Array in pieces:
		var key: String = k[0]
		var kind: String = k[1]
		if (base.get("pieces") as Dictionary).has(key):
			standing += 1
			continue
		if not (main.call("stations_within", p.global_position, VoidBuild.FABRICATOR_RANGE) as Array).has("fabricator"):
			refused.append("%s: no fabricator in range" % kind)
			continue
		var cost: Dictionary = main.call("cost_of", VoidBuild.PIECES[kind].cost)
		var paid: Variant = Inventory.pay(p.inventory, cost)
		if paid == null:
			refused.append("%s: can't pay %s" % [kind, cost])
			continue
		var y: float = base.call("level_for", key, main.call("_cell_ground", key))
		var op := {"op": "place", "key": key, "kind": kind, "y": y, "extra": {"dir": 0}}
		var why: String = main.call("validate_op", op, 1)
		if why != "":
			refused.append("%s: %s" % [kind, why])
			continue
		p.inventory = paid
		main.call("do_op", op)
		placed += 1
		await tree.physics_frame
	var inside := VoidBuild.cell_centre(c + Vector2i(0, 1))
	var y0: float = base.call("level_for", "cell:%d:%d" % [c.x, c.y + 1], main.call("_cell_ground", "cell:%d:%d" % [c.x, c.y + 1]))
	room_in = Vector3(inside.x + 0.6, y0 + 0.5, inside.y)
	door_in = Vector3(c.x * VoidBuild.CELL + 0.5, y0, (c.y + 1.5) * VoidBuild.CELL)
	door_out = Vector3(c.x * VoidBuild.CELL - 1.6, 0, (c.y + 1.5) * VoidBuild.CELL)
	door_out.y = gen.height(door_out.x, door_out.z)
	gen_key = "device:%d:%d" % [c.x + 1, c.y]
	has_room = bool(base.call("breathable", room_in))
	out.append("  %5.0f s  set down the fabricator, placed %d pieces (%d stood already); the room %s (floor %.1f m over the ground at the door)%s" % [_now(), placed, standing, "holds air" if has_room else "HOLDS NO AIR", y0 - door_out.y, "" if refused.is_empty() else "; refused: " + ", ".join(refused)])
	# Go in once to see the door works.
	await _go_home("first look")


## The room's corner cell: the flattest 3 by 3 cells (the room and the airlock's step) within 20 m of 38, 30.
func _flat_site(gen: TerrainGen) -> Vector2i:
	var best := VoidBuild.cell_of(Vector3(38.0, 0, 30.0))
	var best_spread := INF
	for dx in range(-10, 11, 2):
		for dz in range(-10, 11, 2):
			var c := VoidBuild.cell_of(Vector3(38.0, 0, 30.0)) + Vector2i(dx, dz)
			var lo := INF
			var hi := -INF
			var bad := false
			for i in 7:
				for j in 5:
					var x := (c.x - 1) * VoidBuild.CELL + i
					var z := c.y * VoidBuild.CELL + j
					bad = bad or gen.void_at(x, z)
					var h := gen.height(x, z)
					lo = minf(lo, h)
					hi = maxf(hi, h)
			if not bad and hi - lo < best_spread - 0.01:
				best_spread = hi - lo
				best = c
	return best


var door_in := Vector3.ZERO
var gen_key := ""
var death_said := ""


## What has run low enough to turn home for, or "": the suit's air under 40 (the canisters stay the spare,
## switched in by the suit only if the walk home runs long), the gauge under 35, or health under half.
func _low() -> String:
	if not has_room:
		return ""
	if p.vitals.health < 50.0:
		return "hurt"
	if p.vitals.oxygen < 40.0:
		return "air"
	if p.vitals.heat < 35.0:
		return "gauge"
	return ""


## Seal a cracked suit with a patch (H), as the breach hint says.
func _patch() -> void:
	if p.vitals.breach > 0 and p.patching <= 0.0 and Inventory.count(p.inventory, "suit_patch") > 0:
		var cracks := p.vitals.breach
		if p.start_patch():
			out.append("  %5.0f s  patched the suit (%d cracks, o2 %.0f)" % [_now(), cracks, p.vitals.oxygen])


func _inside() -> bool:
	return bool((main.get("base") as Node).call("breathable", p.global_position))


## Walk home to the room through its airlock and wait inside until air and gauge are full; a generator a
## meteor knocked out is repaired first (E on it, a plate and two wire).
func _go_home(why: String) -> void:
	var t := _now()
	var o2 := p.vitals.oxygen
	var g := p.vitals.heat
	if not _inside():
		await _walk_round(door_out, 0.8, 90.0)
		await _walk_to(door_in, 0.4, 20.0)
		await _walk_to(room_in, 0.4, 10.0)
	var base: Node = main.get("base")
	if bool(base.call("is_offline", gen_key)):
		main.call("_repair", gen_key)
		out.append("  %5.0f s  the oxygen generator was knocked out: repaired it (%s)" % [_now(), "back on" if not bool(base.call("is_offline", gen_key)) else "STILL OFF"])
		await tree.physics_frame
	if not _inside():
		stuck += 1
		out.append("  %5.0f s  BOT: not inside the room after the walk (at %s, room %s, holds air %s); stepped in" % [_now(), _v(p.global_position), _v(room_in), base.call("breathable", room_in)])
		p.global_position = room_in
		p.velocity = Vector3.ZERO
		await tree.physics_frame
	trips += 1
	var t_in := _now()
	while (p.vitals.oxygen < 95.0 or p.vitals.heat < 95.0 or p.vitals.breach > 0 or p.vitals.health < 90.0) and _now() < STAY and not p.dead and _now() - t_in < 120.0:
		_patch()
		await tree.process_frame
	out.append("  %5.0f s  home (%s): left with o2 %.0f gauge %.0f, in after %.0f s, inside %.0f s, now o2 %.0f gauge %.0f, room air %.0f" % [_now(), why, o2, g, t_in - t, _now() - t_in, p.vitals.oxygen, p.vitals.heat, float(main.get("room_air"))])


## Mine one node, out through the airlock to it; log how the trip went.
func _mine_trip(node: Node3D) -> void:
	var kind: String = node.get_meta("kind")
	var t := _now()
	var o2 := p.vitals.oxygen + Inventory.count(p.inventory, "oxygen_canister") * Expedition.CANISTER_AIR
	var g := p.vitals.heat
	var d := _flat(node.global_position).distance_to(_flat(room_in))
	if _inside():
		await _walk_to(door_in, 0.4, 10.0)
		await _walk_to(door_out, 0.6, 20.0)
		if _inside():
			stuck += 1
			out.append("  %5.0f s  BOT: still inside after walking out through the airlock (at %s)" % [_now(), _v(p.global_position)])
	var t_out := _now()
	await _walk_round(node.global_position, 2.2, 60.0)
	var off := node.global_position - p.global_position
	if _flat(off).length() > 3.0 or absf(off.y) > 3.0:
		unreachable.append(node)
		out.append("  %5.0f s  %-9s %3.0f m from the room: couldn't get to it (%.1f m off, %.1f m up), skipped" % [_now(), kind, d, _flat(off).length(), off.y])
		return
	var before := p.inventory.duplicate()
	var swings := await _mine(node)
	for k: String in p.inventory:
		var got := Inventory.count(p.inventory, k) - Inventory.count(before, k)
		if got > 0:
			mined[k] = int(mined.get(k, 0)) + got
	var o2_now := p.vitals.oxygen + Inventory.count(p.inventory, "oxygen_canister") * Expedition.CANISTER_AIR
	var out_s := maxf(_now() - t_out, 0.001)
	out.append("  %5.0f s  %-9s %3.0f m from the room, %2d swings, %3.0f s out: air+spares %3.0f -> %3.0f (%.2f/s), gauge %3.0f -> %3.0f (%.2f/s), hp %3.0f%s" % [_now(), kind, d, swings, out_s, o2, o2_now, (o2 - o2_now) / out_s, g, p.vitals.heat, (g - p.vitals.heat) / out_s, p.vitals.health, "" if is_instance_valid(node) and not node.is_queued_for_deletion() else " (broke it)"])


func _wait_out(s: float) -> void:
	var t := _now()
	while _now() - t < s and not p.dead and _low() == "":
		await tree.process_frame


## Every kind of hurt and its cause (each one's first time, then a tally), the lowest health, each hint as
## it is told (with the gauge and air then), every spare canister switched in and why, and the death tip.
func _watch() -> void:
	var hp := p.vitals.health
	var save: SaveData = main.get("save")
	var me := p
	var cans := Inventory.count(p.inventory, "oxygen_canister")
	var o2 := p.vitals.oxygen
	death_said = ""
	me.died.connect(func() -> void:
		death_said = str((main.get("hud") as Node).call("tip_showing")) + " | " + ", ".join(PackedStringArray((main.get("hud") as Node).get("_tips"))), CONNECT_ONE_SHOT)
	while watching and is_instance_valid(me) and me == p:
		await tree.physics_frame
		if not is_instance_valid(me) or me != p:
			return
		if p.vitals.health < hp - 0.01:
			var cause: String = p.hurt_by
			if not hurts.has(cause):
				out.append("  %5.0f s  first hurt by '%s': hp %.0f -> %.0f, o2 %.0f, gauge %.0f, cracks %d" % [_now(), cause, hp, p.vitals.health, p.vitals.oxygen, p.vitals.heat, p.vitals.breach])
			hurts[cause] = snappedf(float(hurts.get(cause, 0.0)) + hp - p.vitals.health, 0.1)
		hp = p.vitals.health
		min_hp = minf(min_hp, hp)
		var c := Inventory.count(p.inventory, "oxygen_canister")
		if c < cans:
			out.append("  %5.0f s  switched in %d canister(s): o2 %.0f -> %.0f, drain %.2f/s (cracks %d, storm x%.2f, module x%.2f), %d left" % [_now(), cans - c, o2, p.vitals.oxygen, p.vitals.drain(p.sprinting), p.vitals.breach, p.vitals.air_scale, p.vitals.module_scale, c])
		cans = c
		o2 = p.vitals.oxygen
		for t: String in save.told:
			if not told_at.has(t):
				told_at[t] = _now()
				out.append("  %5.0f s  hint told [%s]: \"%s\" (o2 %.0f, gauge %.0f)" % [_now(), t, Hints.text(t) if Hints.known(t) and not t.begins_with(Tutorial.PREFIX) else t, p.vitals.oxygen, p.vitals.heat])


func _now() -> float:
	return float((main.get("sky") as Node).get("time")) - t0


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _v(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]


func _ship() -> Node3D:
	for sb: Variant in (main.get("ships") as Array):
		if is_instance_valid(sb):
			return sb as Node3D
	return null


## The nearest node of the kinds, within 70 m of the room and not across the void, that the drill can break.
func _nearest(kinds: Array) -> Node3D:
	var field: Node = main.get("nodes")
	var gen: TerrainGen = main.get("terrain_gen")
	var best: Node3D = null
	var best_d := 70.0
	for body in field.find_children("*", "StaticBody3D", false, false):
		var b := body as Node3D
		if not is_instance_valid(b) or b.is_queued_for_deletion() or not kinds.has(b.get_meta("kind", "")) or unreachable.has(b):
			continue
		var d := _flat(b.global_position).distance_to(_flat(room_in))
		if d >= best_d:
			continue
		var over_void := false
		for i in 12:
			var q := _flat(room_in).lerp(_flat(b.global_position), i / 11.0)
			if gen.void_at(q.x, q.y):
				over_void = true
		if not over_void:
			best_d = d
			best = b
	return best


func _release() -> void:
	for a: String in ["move_forward", "sprint", "jump"]:
		Input.action_release(a)


## Walk to within `near` metres of `to` (flat), facing it; jumps when it stops moving.
func _walk_to(to: Vector3, near: float, give_up: float) -> void:
	var last := p.global_position
	var still := 0.0
	var t := _now()
	while _flat(p.global_position).distance_to(_flat(to)) > near and _now() - t < give_up and not p.dead:
		var d := to - p.global_position
		p.view_yaw = atan2(-d.x, -d.z)
		Input.action_press("move_forward")
		await tree.physics_frame
		var step := _flat(p.global_position).distance_to(_flat(last))
		last = p.global_position
		still = still + 1.0 / Engine.physics_ticks_per_second * Engine.time_scale if step < 0.01 else 0.0
		if still > 0.6:
			still = 0.0
			Input.action_press("jump")
			await tree.physics_frame
			Input.action_release("jump")
	_release()
	for i in 4:
		await tree.physics_frame


## Walk to `to` the way round the room, not through it: while the straight line crosses the room, first
## to the room's outer corner that is the shortest way on with a clear line to it.
func _walk_round(to: Vector3, near: float, give_up: float) -> void:
	var big := room_rect.grow(1.6)
	var corners := [big.position, Vector2(big.end.x, big.position.y), Vector2(big.position.x, big.end.y), big.end]
	for i in 3:
		var here := _flat(p.global_position)
		if not _crosses(here, _flat(to), room_rect.grow(0.4)):
			break
		var best := Vector2.INF
		for k: Vector2 in corners:
			if here.distance_to(k) > 1.0 and not _crosses(here, k, room_rect.grow(0.4)):
				if best == Vector2.INF or here.distance_to(k) + k.distance_to(_flat(to)) < here.distance_to(best) + best.distance_to(_flat(to)):
					best = k
		if best == Vector2.INF:
			break
		await _walk_to(Vector3(best.x, 0, best.y), 0.8, 20.0)
	await _walk_to(to, near, give_up)


func _crosses(a: Vector2, b: Vector2, r: Rect2) -> bool:
	for i in 21:
		if r.has_point(a.lerp(b, i / 20.0)):
			return true
	return false


## Aim at `node` and swing until it breaks (or 40 swings), turning home when the air or gauge runs low.
func _mine(node: Node3D) -> int:
	var swings := 0
	while is_instance_valid(node) and not node.is_queued_for_deletion() and swings < 40 and not p.dead and _low() == "":
		await _fight()
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			break
		var cam: Camera3D = p.get("camera")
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
			while p.vitals.stamina < 60.0 and not p.dead:
				await tree.physics_frame
	return swings


func _attacker() -> Creature:
	for c: Creature in (main.get("creatures") as Array):
		if is_instance_valid(c) and c.state != Creature.State.DEAD and c.global_position.distance_to(p.global_position) < 4.0:
			return c
	return null


## Turn on whatever is at you and swing at it with the blade till it's dead or gone (30 swings at most).
func _fight() -> void:
	var c := _attacker()
	if c == null:
		return
	var kind: String = c.kind
	var hp := p.vitals.health
	var swings := 0
	var t := _now()
	while is_instance_valid(c) and c.state != Creature.State.DEAD and c.global_position.distance_to(p.global_position) < 6.0 and swings < 30 and not p.dead:
		var cam: Camera3D = p.get("camera")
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
	var won := not is_instance_valid(c) or c.state == Creature.State.DEAD
	out.append("  %5.0f s  fought a %s: %d swings, %.0f s, %s, hp %.0f -> %.0f" % [_now(), kind, swings, _now() - t, "killed it" if won else "it got away or I did", hp, p.vitals.health])


## Board a fresh ship above the pilot, travel to `body`, set it down 3 m over the ground, step out and
## wait until awake there (as pt_landings).
func _fly(body: String) -> void:
	var m := tree.current_scene
	var player: VoidPlayer = m.get("player")
	if player.dead:
		for i in 900:
			await tree.process_frame
			if not player.dead:
				break
	var sb := ShipBody.new()
	sb.position = player.global_position + Vector3(0, SolarSystem.ESCAPE_ALTITUDE + 50.0, 0)
	sb.ship.add(Vector3i.ZERO, "cockpit")
	sb.ship.add(Vector3i(0, -1, 0), "hydrogen_thruster", 3)
	sb.ship.add(Vector3i(1, 0, 0), "hydrogen_tank")
	sb.h2 = 4000.0
	m.call("_add_ship", sb)
	player.board(sb)
	await tree.physics_frame
	m.call("travel", body)
	for i in 30:
		await tree.process_frame
	var there := tree.current_scene
	var pl: VoidPlayer = there.get("player")
	for i in 900:
		await tree.process_frame
		if pl.piloting != null:
			break
	if pl.piloting != null:
		var gen: TerrainGen = there.get("terrain_gen")
		pl.piloting.global_position.y = gen.height(pl.piloting.global_position.x, pl.piloting.global_position.z) + 3.0
		pl.piloting.linear_velocity = Vector3.ZERO
		for i in 10:
			await tree.physics_frame
	there.call("interact")
	if pl.piloting != null:
		there.call("interact")
	await _awake()


func _awake() -> void:
	for i in 1200:
		await tree.process_frame
		var pl: VoidPlayer = tree.current_scene.get("player")
		if pl != null and pl.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	for i in 120:
		await tree.process_frame
