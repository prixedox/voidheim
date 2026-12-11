## Run (not part of verify): godot --headless --path godot -- --check=../playtest/pt_firsthour
## Playtest round: the first hour's gathering, played by a bot with the real controls. From the crash it
## walks (move and sprint held, facing where it goes), aims the camera at a node and swings the real drill
## until the node breaks, for what the tutorial's chain asks: a canister, the fabricator and smelter kits and
## a one-cell room with an oxygen generator. It goes home to the pod's air when its tank falls under 40%, and
## jumps when it stops moving. Each node's walk, swings and time, the trips home, the tutorial cards as they
## come and the totals go to /tmp/outhold-playtest/firsthour.txt.
extends RefCounted

## What the chain asks of the ground: canister (ice 2), fabricator kit (stone 8, iron 3), smelter kit
## (stone 20, iron 6), a floor, four walls and a roof (stone 23), an oxygen generator (3 iron ingots from 6
## ore, a copper ingot from 2 ore, ice 4).
const NEED := {"stone": 51, "iron_ore": 15, "ice": 6, "copper_ore": 2}
const NODE_FOR := {"stone": "rock", "iron_ore": "iron", "ice": "ice", "copper_ore": "copper"}
## Game seconds the bot is given.
const BUDGET := 1500.0
const SPEED := 3.0

var out := PackedStringArray()
var t0 := 0.0
var main: Node
var tree: SceneTree
var p: VoidPlayer
var homes := 0
var stuck := 0
var told_seen := {}


func run(m: Node) -> String:
	main = m
	tree = m.get_tree()
	DirAccess.make_dir_recursive_absolute("/tmp/outhold-playtest")
	for i in 1200:
		await tree.process_frame
		p = main.get("player")
		if p != null and p.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	await tree.create_timer(1.0).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	t0 = Time.get_ticks_msec() / 1000.0
	var pod: Node3D = main.get("pod")
	out.append("start %s, pod %.0f m away, pack %s" % [_v(p.global_position), _flat(p.global_position).distance_to(_flat(pod.global_position)), p.inventory])
	# Checks keep the tutorial off unless a pose asks for it; this round plays it.
	main.set("_tut_posed", true)
	# The tutorial's first three steps: look round, then walk (the gathering does the walking).
	for i in 40:
		p.view_yaw += 0.06
		await tree.physics_frame
	Engine.time_scale = SPEED
	_watch()
	var dist_walked := 0.0
	while _now() < BUDGET:
		_cards()
		await _fight()
		_craft()
		var want := _next_want()
		if want == "":
			break
		if p.vitals.oxygen < 40.0 and not _home():
			homes += 1
			var o2 := p.vitals.oxygen
			var d := await _walk_to(pod.global_position, 3.0, 300.0)
			out.append("%6.0f s  home for air (tank %.0f, %.0f m)" % [_now(), o2, d])
			dist_walked += d
			while p.vitals.oxygen < 95.0 and _now() < BUDGET and not p.dead:
				await tree.process_frame
			continue
		var node := _nearest(NODE_FOR[want])
		if node == null:
			out.append("%6.0f s  no %s node loaded near %s" % [_now(), NODE_FOR[want], _v(p.global_position)])
			break
		var kind: String = node.get_meta("kind")
		var from_pod := _flat(node.global_position).distance_to(_flat(pod.global_position))
		var t := _now()
		var d := await _walk_to(node.global_position, 2.2, 120.0)
		dist_walked += d
		var swings := await _mine(node)
		out.append("%6.0f s  %-6s %3.0f m from the pod, walked %3.0f m, %2d swings, %3.0f s, tank %3.0f  %s" % [_now(), kind, from_pod, d, swings, _now() - t, p.vitals.oxygen, _have()])
		if p.dead:
			out.append("%6.0f s  DEAD (o2 %.0f hp %.0f)" % [_now(), p.vitals.oxygen, p.vitals.health])
			break
	Engine.time_scale = 1.0
	_release()
	_cards()
	out.append("end at %.0f game s: %s, walked %.0f m, %d trips home for air, %d times stuck, %d kills" % [_now(), _have(), dist_walked, homes, stuck, kills])
	print("firsthour ", "\n firsthour ".join(out))
	var f := FileAccess.open("/tmp/outhold-playtest/firsthour.txt", FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	return ""


func _now() -> float:
	return (main.get("sky") as Node).get("time") - _start_sky


var _start_sky := -1.0:
	get:
		if _start_sky < 0.0:
			_start_sky = (main.get("sky") as Node).get("time")
		return _start_sky


func _cards() -> void:
	var save: SaveData = main.get("save")
	for t: String in save.told:
		if t.begins_with(Tutorial.PREFIX) and not told_seen.has(t):
			told_seen[t] = true
			out.append("%6.0f s  tutorial step done: %s" % [_now(), t.trim_prefix(Tutorial.PREFIX)])


func _have() -> String:
	var parts := PackedStringArray()
	for k: String in NEED:
		parts.append("%s %d/%d" % [k, Inventory.count(p.inventory, k), NEED[k]])
	return ", ".join(parts)


func _next_want() -> String:
	for k: String in ["ice", "stone", "iron_ore", "copper_ore"]:
		if Inventory.count(p.inventory, k) < NEED[k]:
			return k
	return ""


func _home() -> bool:
	return (main.get("pod") as Node).call("breathable_at", p.global_position)


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _v(v: Vector3) -> String:
	return "(%.0f, %.0f, %.0f)" % [v.x, v.y, v.z]


func _nearest(kind: String) -> Node3D:
	var field: Node = main.get("nodes")
	var best: Node3D = null
	var best_d := INF
	for body in field.find_children("*", "StaticBody3D", false, false):
		var b := body as Node3D
		if not is_instance_valid(b) or b.is_queued_for_deletion() or b.get_meta("kind", "") != kind:
			continue
		var d := b.global_position.distance_to(p.global_position)
		if d < best_d:
			best_d = d
			best = b
	return best


func _release() -> void:
	for a: String in ["move_forward", "sprint", "jump"]:
		Input.action_release(a)


## Walk to within `near` metres of `to` (flat), facing it, sprinting while there's stamina; jumps when it
## stops moving. Returns the metres walked.
func _walk_to(to: Vector3, near: float, give_up: float) -> float:
	var walked := 0.0
	var last := p.global_position
	var still := 0.0
	var t := _now()
	while _flat(p.global_position).distance_to(_flat(to)) > near and _now() - t < give_up and not p.dead:
		var d := to - p.global_position
		p.view_yaw = atan2(-d.x, -d.z)
		Input.action_press("move_forward")
		if p.vitals.stamina > 20.0:
			Input.action_press("sprint")
		elif p.vitals.stamina < 2.0:
			Input.action_release("sprint")
		await tree.physics_frame
		var step := _flat(p.global_position).distance_to(_flat(last))
		walked += step
		last = p.global_position
		still = still + get_physics_delta() if step < 0.01 else 0.0
		if still > 0.6:
			stuck += 1
			still = 0.0
			Input.action_press("jump")
			await tree.physics_frame
			Input.action_release("jump")
	_release()
	for i in 6:
		await tree.physics_frame
	return walked


func get_physics_delta() -> float:
	return 1.0 / Engine.physics_ticks_per_second * Engine.time_scale


## Aim at `node` and swing until it breaks (or 60 swings). Returns the swings.
func _mine(node: Node3D) -> int:
	var swings := 0
	while is_instance_valid(node) and not node.is_queued_for_deletion() and swings < 60 and not p.dead:
		if _attacker() != null:
			await _fight()
		var cam: Camera3D = p.get("camera")
		var aim := node.global_position + Vector3(0, 0.5, 0)
		var d := (aim - cam.global_position).normalized()
		p.view_yaw = atan2(-d.x, -d.z)
		p.view_pitch = asin(clampf(d.y, -1.0, 1.0))
		await tree.physics_frame
		if swings == 0:
			var f := -cam.global_basis.z
			if f.dot((aim - cam.global_position).normalized()) < 0.95:
				out.append("        aim off: camera looks %s, node is %s" % [f, (aim - cam.global_position).normalized()])
		p.call("_try_swing")
		swings += 1
		for i in 40:
			await tree.physics_frame
			if not is_instance_valid(node) or node.is_queued_for_deletion():
				break
			if float(p.get("_swing_cooldown")) <= 0.0 and i > 12:
				break
		if p.vitals.stamina < 10.0:
			while p.vitals.stamina < 60.0:
				await tree.physics_frame
	return swings


## Every hurt the pilot takes, with what's near: a creature, the speed it landed at, the cold.
func _watch() -> void:
	var hp := p.vitals.health
	var vy := 0.0
	while is_instance_valid(p) and _now() < BUDGET:
		await tree.physics_frame
		if not is_instance_valid(p):
			return
		if p.vitals.health < hp - 0.5:
			var near := PackedStringArray()
			for c: Creature in (main.get("creatures") as Array):
				if is_instance_valid(c) and c.global_position.distance_to(p.global_position) < 12.0:
					near.append("%s %.0f m" % [c.get("kind"), c.global_position.distance_to(p.global_position)])
			out.append("%6.0f s  hurt %.0f -> %.0f by %s, fell at %.1f m/s, heat %.0f, near: %s" % [_now(), hp, p.vitals.health, p.get("hurt_by"), -vy, p.vitals.heat, ", ".join(near)])
		hp = p.vitals.health
		vy = p.velocity.y


var kills := 0


## A living creature within 4 m, or null.
func _attacker() -> Creature:
	for c: Creature in (main.get("creatures") as Array):
		if is_instance_valid(c) and c.state != Creature.State.DEAD and c.global_position.distance_to(p.global_position) < 4.0:
			return c
	return null


## Turn on whatever is at you and swing at it till it's dead or gone (30 swings at most).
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
	if won:
		kills += 1
	out.append("%6.0f s  fought a %s: %d swings, %.0f s, %s, hp %.0f -> %.0f" % [_now(), kind, swings, _now() - t, "killed it" if won else "it got away or I did", hp, p.vitals.health])


## What the pack makes, made the moment it can be (the canister once, then the fabricator kit), on top of
## the chain's NEED.
func _craft() -> void:
	for id: String in ["oxygen_canister", "fabricator_kit"]:
		if Inventory.count(p.inventory, id) > 0 or made.has(id):
			continue
		var r: Variant = Recipes.make(id, p.inventory, ["suit"])
		if r != null:
			p.inventory = r
			made[id] = true
			out.append("%6.0f s  made a %s in the pack" % [_now(), id])


var made := {}
