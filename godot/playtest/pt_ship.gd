## Run (not part of verify): godot --headless --path godot -- --check=../playtest/pt_ship
## Playtest round: the first ship. A pilot on the "ship" goal gets the parts a player could make (each one's
## recipe and station is logged), sets a fabricator kit down, and builds what the goal asks, "a cockpit and
## thrusters on every side", with a hydrogen tank, the first block through the real place_ship_block (aimed
## at the ground) and the rest through the ship_place op it sends. It boards (E, aimed at the cockpit),
## fills the tank (R), holds Space up past SolarSystem.ESCAPE_ALTITUDE, opens the system map (M), comes down
## holding the descend key in pulses as a careful pilot would, and steps out (E). Then it boards again,
## hovers 20 m up and steps out there. Two ships: ion thrusters (the cheap first ship) and hydrogen thrusters.
## Logged to /tmp/outhold-playtest/ship.txt: cost, climb time and top speed, fuel used, whether the "ship"
## and "travel" goals move on, touchdown speed, block wear, where it came down, and what stepping out does.
extends RefCounted

const OUT := "/tmp/outhold-playtest/ship.txt"

var out := PackedStringArray()
var main: Node
var tree: SceneTree
var p: VoidPlayer
var gen: TerrainGen
var hud: Node
var said := PackedStringArray()


func run(m: Node) -> String:
	main = m
	tree = m.get_tree()
	DirAccess.make_dir_recursive_absolute("/tmp/outhold-playtest")
	p = main.get("player")
	gen = main.get("terrain_gen")
	hud = main.get("hud")
	for i in 1200:
		await tree.process_frame
		if p.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	await tree.create_timer(1.0).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var save: SaveData = main.get("save")
	save.goal = Goals.index("ship")
	_log("air %.2f (Outhold pressure %.0f), pilot gravity %.1f, ship gravity %.1f" % [clampf(float((main.get("planet") as Dictionary).get("pressure", 0.0)) / 60000.0, 0.0, 1.0), float((main.get("planet") as Dictionary).get("pressure", 0.0)), FootMotor.GRAVITY * p.gravity_scale, Ship.MOON_GRAVITY])
	var start := p.global_position
	# First the ship as the goal's words have it (no tank), then one with hydrogen thrusters and a tank.
	for i in 2:
		var variant: String = ["ion_thruster", "hydrogen_thruster"][i]
		_log("== %s ship%s" % [variant, " with a hydrogen tank" if i == 1 else ", as the goal says"])
		await _round(variant, i == 1, start + Vector3(40, 0, 0) + Vector3(0, 0, 90) * i)
		if p.dead:
			break
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	return ""


## The ship for `thruster`, built from the ground up as a player must (only faces in sight take a block):
## the thruster lifting it first, on the ground, then the cockpit on it, a thruster pushing each other way
## round the cockpit, and with `tank` a hydrogen tank behind.
func _design(thruster: String, tank: bool) -> Array:
	var out := [
		[Vector3i(0, 0, 0), thruster, 3],
		[Vector3i(0, 1, 0), "cockpit", 0],
		[Vector3i(0, 2, 0), thruster, 2],
		[Vector3i(1, 1, 0), thruster, 0],
		[Vector3i(-1, 1, 0), thruster, 1],
		[Vector3i(0, 1, 1), thruster, 4],
		[Vector3i(0, 1, -1), thruster, 5],
	]
	if tank:
		out.append([Vector3i(0, 1, -2), "hydrogen_tank", 0])
	return out


func _round(thruster: String, tank: bool, near: Vector3) -> void:
	var save: SaveData = main.get("save")
	var design := _design(thruster, tank)
	# What it costs, and whether a player can make each part.
	var total := {}
	for b: Array in design:
		total = Inventory.merge(total, main.call("cost_of", Ship.new().block_cost(b[1])))
	var parts := PackedStringArray()
	for id: String in total:
		parts.append("%d %s (%s)" % [total[id], id, _made_at(id)])
	_log("cost: %s" % ", ".join(parts))
	# The pack: the parts, a fabricator kit, hydrogen cells for the tank.
	p.inventory = Inventory.merge(p.inventory, total)
	p.inventory = Inventory.add(p.inventory, "fabricator_kit", 1)
	p.inventory = Inventory.add(p.inventory, "hydrogen_cell", 8)
	# Somewhere flat-ish, away from the pod and the last round's ship.
	var spot := _flat_spot(near)
	p.global_position = Vector3(spot.x, gen.height(spot.x, spot.z) + 0.5, spot.z)
	p.velocity = Vector3.ZERO
	await _frames(90)
	# Ship blocks far from a fabricator are refused, with a reason.
	await _aim(p.global_position + Vector3(0, 0, -6))
	var before := (main.get("ships") as Array).size()
	var refused: bool = not main.call("place_ship_block")
	_log("no fabricator near: block refused %s, says \"%s\"" % [refused and (main.get("ships") as Array).size() == before, _msg()])
	# The fabricator, set down facing -z, then the ship's first block on the ground beside it.
	p.view_yaw = 0.0
	await _frames(5)
	main.call("_on_place", "fabricator_kit")
	await _frames(10)
	var fab := _station("fabricator")
	_log("fabricator at %s, %.1f m away" % [_v(fab), fab.distance_to(p.global_position)])
	var ground := Vector3(p.global_position.x + 6.0, 0, p.global_position.z + 2.0)
	ground.y = gen.height(ground.x, ground.z)
	await _aim(ground)
	main.set("ship_build", true)
	main.set("_ship_kind", design[0][1])
	main.set("_ship_dir", design[0][2])
	if not main.call("place_ship_block"):
		_log("first block not placed: \"%s\"" % _msg())
		return
	var sb: ShipBody = (main.get("ships") as Array).back()
	for b: Array in design.slice(1):
		var c: Vector3i = b[0]
		var paid: Variant = Inventory.pay(p.inventory, main.call("cost_of", sb.ship.block_cost(b[1])))
		var op := {"op": "ship_place", "sid": sb.sid, "cell": [c.x, c.y, c.z], "kind": b[1], "dir": b[2]}
		var why: String = main.call("validate_op", op, main.multiplayer.get_unique_id())
		if paid == null or why != "":
			_log("block %s at %s refused: %s" % [b[1], c, why if why != "" else "can't pay"])
			continue
		p.inventory = paid
		main.call("do_op", op)
	main.set("ship_build", false)
	p.building = false
	_log("built %d blocks, %.0f kg, up-thrust %.0f kN, lifts %s, torque %.0f" % [sb.ship.blocks.size(), sb.ship.mass(), sb.ship.thrust(sb.air)[2] / 1000.0, sb.ship.can_lift(sb.gravity, sb.air), sb.ship.torque() + ShipBody.COCKPIT_TORQUE])
	# Let it settle on the ground, then see the goal.
	await _wait(3.0)
	_log("resting: tilt %.1f deg, speed %.2f, wear %s" % [_tilt(sb), sb.linear_velocity.length(), sb.wear])
	await _wait(1.5)
	_log("goal now: %s" % Goals.LIST[mini(save.goal, Goals.LIST.size() - 1)][0])
	# Board: E aimed at the cockpit.
	await _board(sb)
	if p.piloting != sb:
		_log("boarding failed: \"%s\"" % _msg())
		return
	# Fill the tank: R in the cockpit.
	var cells := Inventory.count(p.inventory, "hydrogen_cell")
	await _press("rotate")
	await _frames(5)
	_log("refuel (R): %d cells used, h2 %.0f of %.0f, says \"%s\"" % [cells - Inventory.count(p.inventory, "hydrogen_cell"), sb.h2, sb.ship.h2_capacity(), _msg()])
	var home := sb.global_position
	var h2_start := sb.h2
	var hp_start := p.vitals.health
	# M below the escape height.
	await _wait(0.5)
	await _press("system_map")
	await _frames(3)
	_log("M on the ground: map %s, says \"%s\"" % ["open" if main.get("system_map").visible else "shut", _msg()])
	_close_maps()
	# Climb: Space held.
	var t := 0.0
	var top := 0.0
	var lifted := -1.0
	Input.action_press("jump")
	while main.call("_altitude", sb) < SolarSystem.ESCAPE_ALTITUDE + 20.0 and t < 120.0:
		await tree.physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		top = maxf(top, sb.linear_velocity.y)
		if lifted < 0.0 and sb.global_position.y > home.y + 1.0:
			lifted = t
	Input.action_release("jump")
	_log("climb: off the ground after %.1f s, %.0f m up after %.1f s, top climb %.0f m/s, h2 used %.0f, drifted %.1f m, tilt %.1f deg" % [lifted, main.call("_altitude", sb), t, top, h2_start - sb.h2, _flat(sb.global_position).distance_to(_flat(home)), _tilt(sb)])
	# Let go: the dampeners stop it.
	var stop := 0.0
	while sb.linear_velocity.length() > 0.5 and stop < 30.0:
		await tree.physics_frame
		stop += 1.0 / Engine.physics_ticks_per_second
	_log("let go: stopped in %.1f s at %.0f m, h2 now %.0f" % [stop, main.call("_altitude", sb), sb.h2])
	await _press("system_map")
	await _frames(3)
	var sm: Node = main.get("system_map")
	var open: bool = sm.visible
	var head := ""
	var can_go := PackedStringArray()
	if open:
		for l: Label in sm.find_children("*", "Label", true, false):
			if l.text.begins_with("SYSTEM MAP"):
				head = l.text
		for b: Button in sm.find_children("*", "Button", true, false):
			if not b.disabled and b.visible:
				can_go.append(b.text)
	_log("M up high: map %s, \"%s\", buttons enabled: %s" % ["open" if open else "shut (\"%s\")" % _msg(), head, ", ".join(can_go)])
	for body: String in SolarSystem.BODIES:
		if body != save.body:
			_log("  trip to %s: %.0f h2 (aboard %.0f)" % [body, SolarSystem.trip_fuel(save.body, body) * (2.0 if body == "ring_station" else 1.0), sb.h2])
	_close_maps()
	await _wait(1.5)
	_log("goal after the climb: %s (travel is met only on arriving elsewhere)" % Goals.LIST[mini(save.goal, Goals.LIST.size() - 1)][0])
	# Come down: the descend key held in pulses, so the fall speed stays under what the height allows.
	var landing := await _descend(sb, home)
	_log("down: %s" % landing)
	_log("pilot health %.0f -> %.0f in the flight, h2 used in all %.0f" % [hp_start, p.vitals.health, h2_start - sb.h2])
	# Step out after a normal landing.
	await _step_out(sb, "after landing")
	if not tank:
		return
	# Board again, hover 20 m up, step out.
	await _board(sb)
	if p.piloting != sb:
		_log("second boarding failed: \"%s\"" % _msg())
		return
	Input.action_press("jump")
	while main.call("_altitude", sb) < 20.0:
		await tree.physics_frame
	Input.action_release("jump")
	await _wait(2.5)
	await _step_out(sb, "hovering %.0f m up" % main.call("_altitude", sb))
	if p.dead:
		_log("pilot dead")


## Hold the descend key while falling slower than the height allows; let go and the dampeners brake.
func _descend(sb: ShipBody, home: Vector3) -> String:
	var t := 0.0
	var worst := 0.0
	var impact := 0.0
	var prev := 0.0
	var still := 0.0
	var wear_before := _wear(sb)
	while t < 240.0:
		await tree.physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		var alt: float = main.call("_altitude", sb)
		var fall := -sb.linear_velocity.y
		# A pilot's feel: fast high up, slow near the ground (the ship's origin is ~1.3 m above its feet).
		var want := clampf((alt - 1.3) * 0.25, 1.5, 40.0)
		if fall < want:
			Input.action_press("sprint")
		else:
			Input.action_release("sprint")
		worst = maxf(worst, fall)
		if prev > 1.0 and fall < prev * 0.4:
			impact = maxf(impact, prev)
		prev = fall
		if absf(sb.linear_velocity.y) < 0.2 and alt < 8.0:
			still += 1.0 / Engine.physics_ticks_per_second
			if still > 1.5:
				break
		else:
			still = 0.0
	Input.action_release("sprint")
	return "%.0f s, fastest fall %.0f m/s, touchdown %.1f m/s, wear %.0f -> %.0f (%d blocks worn, %d left), %.1f m from lift-off, tilt %.1f deg" % [t, worst, impact, wear_before, _wear(sb), sb.wear.size(), sb.ship.blocks.size(), _flat(sb.global_position).distance_to(_flat(home)), _tilt(sb)]


## E in the cockpit, then three seconds on foot: the drop, health, what was said.
func _step_out(sb: ShipBody, when: String) -> void:
	var hp := p.vitals.health
	var alt: float = main.call("_altitude", sb)
	p.hurt_by = ""
	await _press("interact")
	await _frames(2)
	var said_now := _msg()
	var left := "left at the first E" if p.piloting == null else "held back at the first E (\"%s\"), " % said_now
	# Held back? The pilot means it: E again.
	if p.piloting != null:
		await _wait(0.5)
		await _press("interact")
		await _frames(2)
		left += "left at the second E" if p.piloting == null else "still aboard after a second E"
	var y0 := p.global_position.y
	var fastest := 0.0
	var feet := p.global_position.y - gen.height(p.global_position.x, p.global_position.z)
	for i in 240:
		await tree.physics_frame
		fastest = maxf(fastest, -p.velocity.y)
		if p.dead:
			break
	_log("step out %s (ship base %.1f m over the ground): %s, feet %.1f m over the ground, fell %.1f m at up to %.1f m/s, health %.0f -> %.0f (a landing that fast costs %.0f)" % [when, alt, left, feet, y0 - p.global_position.y, fastest, hp, p.vitals.health, VoidCombat.fall_damage(fastest) * p.damage_scale])


func _board(sb: ShipBody) -> void:
	var side := sb.global_position + sb.global_basis.x * 6.0
	p.global_position = Vector3(side.x, gen.height(side.x, side.z) + 0.5, side.z)
	p.velocity = Vector3.ZERO
	await _frames(20)
	await _aim(sb.global_position + sb.global_basis.y * sb.ship.cell_size())
	await _press("interact")
	await _frames(3)


func _press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await tree.process_frame
	var r := InputEventAction.new()
	r.action = action
	r.pressed = false
	Input.parse_input_event(r)
	await tree.process_frame


## Turn the view toward `at` from the camera, a few frames so the camera's swing settles.
func _aim(at: Vector3) -> void:
	for i in 8:
		var d := (at - p.camera.global_position).normalized()
		p.view_yaw = atan2(-d.x, -d.z)
		p.view_pitch = asin(d.y)
		await tree.process_frame


func _close_maps() -> void:
	for n: String in ["system_map", "world_map"]:
		var c: Node = main.get(n)
		if c.visible:
			c.call("close")


func _log(line: String) -> void:
	out.append(line)
	print("ship ", line)


func _msg() -> String:
	return (hud.get("_message") as Label).text


func _made_at(id: String) -> String:
	for r: String in Recipes.DEFS:
		if (Recipes.DEFS[r].out as Dictionary).has(id):
			var tier := Milestones.recipe_tier_of(r)
			return "%s%s" % [Recipes.DEFS[r].get("station", "hand"), ", tier %d" % tier if tier > 0 else ""]
	return "no recipe"


func _station(kind: String) -> Vector3:
	var best := Vector3.INF
	for st: Node3D in (main.get("stations") as Array):
		if st.get("kind") == kind and st.global_position.distance_to(p.global_position) < best.distance_to(p.global_position):
			best = st.global_position
	return best


func _flat_spot(near: Vector3) -> Vector3:
	var best := near
	var best_s := INF
	for i in 40:
		var c := near + Vector3(randf_range(-30, 30), 0, randf_range(-30, 30))
		var s := 0.0
		for o: Vector2 in [Vector2(8, 0), Vector2(-8, 0), Vector2(0, 8), Vector2(0, -8)]:
			s += absf(gen.height(c.x + o.x, c.z + o.y) - gen.height(c.x, c.z))
		if s < best_s:
			best_s = s
			best = c
	return best


func _wear(sb: ShipBody) -> float:
	var w := 0.0
	for c: Vector3i in sb.wear:
		w += float(sb.wear[c])
	return w


func _tilt(sb: ShipBody) -> float:
	return rad_to_deg(acos(clampf(sb.global_basis.y.dot(Vector3.UP), -1.0, 1.0)))


func _wait(s: float) -> void:
	await tree.create_timer(s).timeout


func _frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _v(v: Vector3) -> String:
	return "(%.0f, %.0f, %.0f)" % [v.x, v.y, v.z]
