## Run (not part of verify): godot --headless --path godot --fixed-fps 60 -- --check=../playtest/pt_nightfight
##   [--pt-gear=start|parry|blade|flee (comma list; all four by default)] [--pt-kind=<kind>,…] [--pt-runs=N]
## Playtest round PT10: night fights with the starting gear. Every kind Outhold spawns in the open
## (Creatures.for_region over every region, by night) comes as its night band (Creatures.band_size, rolls
## spread over the runs) 10 m in front of a fresh pilot, out of the pod's air, at night, with the world's own
## spawns held off. The bot fights with the real controls: it aims the camera at the nearest creature it can
## hit, walks in (move_forward, sprinting to close), swings (_try_swing; a heavy _try_heavy after holding
## HEAVY_HOLD when the heavy's damage through the plates per second beats the light combo's), and backs off
## (move_back, facing it) when its stamina is low until it has half back. "start" is the hand drill alone and
## never guards: a floor for a player who only swings. "parry" is the same pack, but the bot raises its guard
## (the block action's _guard_up) just before each strike meant for it lands, inside VoidCombat.PARRY_WINDOW:
## a player who has learnt the wind-up. "blade" adds the iron blade (Recipes "iron_blade", the first weapon
## the fabricator makes), swing only. "flee" turns and sprints away from the band for 60 s instead (sprint
## while there's stamina, turning aside when it runs into something): escaped when nothing chases it any more.
## Guarded points along the way are kept from rousing their guards. A thief (passive) is chased 40 s at most.
## Each run's win/loss, time, hp lost, swings, parries, damage dealt and what hurt or killed the pilot go to
## /tmp/outhold-playtest/nightfight[_<gear>].txt. --pt-trace prints each creature's state changes and the
## fleeing pilot's footing every 3 s.
## --fixed-fps 60 keeps every frame a 60th of a game second and runs as fast as the machine can.
extends RefCounted

## Open ground away from the pod (its air reaches 12 m): flat enough, nothing in the way.
const ARENA := Vector2(-70.0, 60.0)
const BAND_AT := 10.0
const FIGHT_CAP := 120.0
const FLEE_SECONDS := 60.0
const RUNS := 4

var main: Node
var tree: SceneTree
var p: VoidPlayer
var gen: TerrainGen
var out := PackedStringArray()
var stuck := 0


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
	var gears := _arg("gear", "start,parry,blade,flee").split(",")
	var runs := int(_arg("runs", str(RUNS)))
	var kinds: Array[String] = []
	for r: int in TerrainGen.Region.values():
		for k: String in Creatures.for_region(r as TerrainGen.Region, true, "outhold"):
			if not kinds.has(k):
				kinds.append(k)
	kinds.sort()
	var only := _arg("kind", "")
	if only != "":
		kinds = kinds.filter(func(k: String) -> bool: return only.split(",").has(k))
	out.append("kinds in the open at night: %s; pod at %s, arena %s, difficulty %s, damage_scale %.2f" % [kinds, _v((main.get("pod") as Node3D).global_position), ARENA, main.get("save").difficulty, p.damage_scale])
	for gear: String in gears:
		out.append("== %s" % gear)
		for kind: String in kinds:
			var wins := 0
			var lost := 0.0
			var t_sum := 0.0
			var n_runs := runs if gear != "flee" else maxi(2, runs / 2)
			for i in n_runs:
				var n := Creatures.band_size(kind, true, (float(i) + 0.5) / float(n_runs))
				var r: Dictionary
				if gear == "flee":
					r = await _flee(kind, n)
				else:
					r = await _fight(kind, n, gear)
				out.append("  %-13s x%d  %s" % [kind, n, r.line])
				print("nightfight %s %s x%d %s" % [gear, kind, n, r.line])
				wins += 1 if r.won else 0
				lost += float(r.lost)
				t_sum += float(r.t)
			out.append("  %-13s %s %d/%d, mean %.0f s, mean hp lost %.0f" % [kind, "escaped" if gear == "flee" else "won", wins, n_runs, t_sum / n_runs, lost / n_runs])
	out.append("bot stuck %d times" % stuck)
	print("nightfight ", "\n nightfight ".join(out))
	var name := "nightfight" if gears.size() == 4 else "nightfight_" + "_".join(gears)
	var f := FileAccess.open("/tmp/outhold-playtest/%s.txt" % name, FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	return ""


func _arg(key: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--pt-%s=" % key):
			return a.get_slice("=", 1)
	return fallback


func _const(name: String) -> Variant:
	return (main.get_script() as Script).get_script_constant_map()[name]


func _v(v: Vector3) -> String:
	return "(%.0f, %.0f, %.0f)" % [v.x, v.y, v.z]


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _release() -> void:
	for a: String in ["move_forward", "move_back", "sprint", "jump"]:
		Input.action_release(a)


## A fresh pilot at the arena by night, the world's own creatures gone and its spawns held off; the band
## `BAND_AT` m in front. Returns the band.
func _set_up(kind: String, n: int, pack: Dictionary) -> Array[Creature]:
	_release()
	while p.dead:
		await tree.process_frame
	for c: Creature in (main.get("creatures") as Array).duplicate():
		if is_instance_valid(c):
			c.queue_free()
	var sky: Node = main.get("sky")
	sky.time = floorf(sky.time / SkyCycle.DAY_SECONDS) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.85
	p.global_position = Vector3(ARENA.x, gen.height(ARENA.x, ARENA.y) + 0.3, ARENA.y)
	p.velocity = Vector3.ZERO
	p.vitals = Vitals.new()
	p.inventory = pack.duplicate()
	p.condition = {}
	p.levels = {}
	p.trauma = Hardship.none()
	p.hurt_by = ""
	_last_by = ""
	p.view_yaw = 0.0
	p.view_pitch = 0.0
	main.set("_spawn_timer", 1e9)
	# Guarded points the bot runs past would bring their guards into the fight.
	var guarded: Dictionary = main.get("_guarded")
	for id: String in (main.get("points") as Node).get("built"):
		guarded[id] = true
	for i in 30:
		await tree.physics_frame
	# view_yaw 0 looks along -z: the band stands there.
	var at := p.global_position + Vector3(0, 0, -BAND_AT)
	return main.call("spawn_band", kind, at, n)


func _living(band: Array[Creature]) -> Array[Creature]:
	return band.filter(func(c: Variant) -> bool: return is_instance_valid(c) and (c as Creature).state != Creature.State.DEAD)


## Whether a blow can land on `c` now: not high in the air, not under the ground.
func _hittable(c: Creature) -> bool:
	return not c.aloft() and c.state != Creature.State.BURROW


func _look_at(c: Creature) -> void:
	var cam: Camera3D = p.get("camera")
	var d := (c.global_position + Vector3(0, 0.4 * float(c.def.size), 0) - cam.global_position).normalized()
	p.view_yaw = atan2(-d.x, -d.z)
	p.view_pitch = asin(clampf(d.y, -1.0, 1.0))


## The swing's base damage with `pack` (as main._on_swung works it out).
func _base_damage(pack: Dictionary) -> float:
	var weapon := Gear.best(pack, "weapon")
	if weapon != "":
		return Gear.damage({}, weapon)
	return Gear.damage({}, Gear.best(pack, "drill")) * float(_const("DRILL_AS_WEAPON"))


## Whether a heavy swing does more through `armor` per second than the light combo.
func _heavy_pays(base: float, armor: float) -> bool:
	var light := 0.0
	var light_t := 0.0
	for i in VoidCombat.COMBO_DAMAGE.size():
		light += VoidCombat.apply_armor(base * VoidCombat.COMBO_DAMAGE[i], armor)
		light_t += VoidCombat.COMBO_COOLDOWN[i]
	var heavy := VoidCombat.apply_armor(base * VoidCombat.HEAVY_DAMAGE, armor) / (VoidCombat.HEAVY_COOLDOWN + VoidCombat.HEAVY_HOLD)
	return heavy > light / light_t


func _fight(kind: String, n: int, gear: String) -> Dictionary:
	var pack := {"hand_drill": 1, "iron_blade": 1} if gear == "blade" else {"hand_drill": 1}
	var parry := gear == "parry"
	var parries := 0
	var parried := 0
	var guard_t := -1.0
	var band := await _set_up(kind, n, pack)
	var base := _base_damage(pack)
	var hp0: Array[float] = []
	for c in band:
		hp0.append(c.max_hp)
	var dt := 1.0 / Engine.physics_ticks_per_second
	var t := 0.0
	var light := 0
	var heavy := 0
	var backing := false
	var charge := -1.0
	var hp := p.vitals.health
	var hurts := {}
	var blows := 0
	var last := p.global_position
	var still := 0.0
	var first_contact := -1.0
	var close_t := 0.0
	var cap := 40.0 if Creatures.DEFS[kind].get("passive", false) else FIGHT_CAP
	while t < cap and not p.dead:
		main.set("_spawn_timer", 1e9)
		var alive := _living(band)
		if alive.is_empty():
			break
		var target: Creature = null
		var best := INF
		for c in alive:
			var d := _flat(c.global_position).distance_to(_flat(p.global_position))
			if _hittable(c):
				d -= 1000.0
			if d < best:
				best = d
				target = c
		_look_at(target)
		var dist := _flat(target.global_position).distance_to(_flat(p.global_position))
		var reach := float(_const("MELEE_RANGE")) + float(target.def.size) * 0.5
		if dist < 4.0:
			close_t += dt
			if first_contact < 0.0:
				first_contact = t
		if p.vitals.stamina < 12.0:
			backing = true
		elif p.vitals.stamina > 50.0:
			backing = false
		Input.action_release("move_forward")
		Input.action_release("move_back")
		Input.action_release("sprint")
		if parry and guard_t < 0.0 and _strike_due(alive):
			charge = -1.0
			guard_t = 0.0
			p.set("_guard_up", 0.0)
			parries += 1
		if guard_t >= 0.0:
			guard_t += dt
			if guard_t > 0.4:
				guard_t = -1.0
				p.set("_guard_up", -1.0)
		elif backing:
			charge = -1.0
			Input.action_press("move_back")
		elif _hittable(target) and dist < reach - 0.3:
			var armor := float(target.def.get("armor", 0.0))
			if charge >= 0.0:
				charge += dt
				if charge >= VoidCombat.HEAVY_HOLD:
					if float(p.get("_swing_cooldown")) <= 0.0:
						p.call("_try_heavy")
						heavy += 1
					charge = -1.0
			elif float(p.get("_swing_cooldown")) <= 0.0:
				if _heavy_pays(base, armor) and p.vitals.stamina >= VoidCombat.HEAVY_STAMINA + 4.0:
					charge = 0.0
				else:
					p.call("_try_swing")
					light += 1
		elif _hittable(target) or dist > 6.0:
			charge = -1.0
			Input.action_press("move_forward")
			if dist > 5.0 and p.vitals.stamina > 40.0:
				Input.action_press("sprint")
		await tree.physics_frame
		t += dt
		for c in band:
			if is_instance_valid(c) and int(c.state) != int(c.get_meta("pt_state", -1)):
				if c.state == Creature.State.STAGGER and guard_t >= 0.0:
					parried += 1
				c.set_meta("pt_state", int(c.state))
				if OS.get_cmdline_user_args().has("--pt-trace"):
					print("trace %.2f %s#%d %s dist %.1f hp %.0f facing-dot %.2f" % [t, c.kind, c.cid, Creature.State.keys()[c.state], _flat(c.global_position).distance_to(_flat(p.global_position)), c.hp, c.global_basis.z.dot((p.global_position - c.global_position).normalized())])
		if p.vitals.health < hp - 0.01:
			_hurt(hurts, hp - p.vitals.health)
			blows += 1
		hp = p.vitals.health
		var moving := Input.is_action_pressed("move_forward") or Input.is_action_pressed("move_back")
		var step := _flat(p.global_position).distance_to(_flat(last))
		last = p.global_position
		still = still + dt if moving and step < 0.005 else 0.0
		if still > 0.8:
			stuck += 1
			still = 0.0
	_release()
	p.set("_guard_up", -1.0)
	var dealt := 0.0
	for i in band.size():
		var c := band[i]
		dealt += hp0[i] - (maxf(0.0, c.hp) if is_instance_valid(c) else 0.0)
	var killed := band.size() - _living(band).size()
	var won := _living(band).is_empty() and not p.dead
	var why := "won" if won else ("DIED (%s)" % _hurt_line(hurts)) if p.dead else "TIMEOUT"
	var lost := 100.0 - (0.0 if p.dead else p.vitals.health)
	var line := "%-24s %5.1f s  hp lost %3.0f  swings %2d light %2d heavy  guards %2d (%d stunned)  killed %d/%d  dealt %4.0f of %4.0f  blows taken %2d  o2 %3.0f  breach %d  in reach %4.1f s  hurt: %s" % [
		why, t, lost, light, heavy, parries, parried, killed, band.size(), dealt, _sum(hp0), blows, p.vitals.oxygen, p.vitals.breach, close_t, _hurt_line(hurts)]
	_clear(band)
	return {"won": won, "lost": lost, "t": t, "line": line}


## Turn from the band and run: sprint while there's stamina, else run. Escaped when, at the end, nothing is
## chasing any more (back to wandering).
func _flee(kind: String, n: int) -> Dictionary:
	var band := await _set_up(kind, n, {"hand_drill": 1})
	# Let them see the pilot first.
	for i in 30:
		await tree.physics_frame
	var dt := 1.0 / Engine.physics_ticks_per_second
	var t := 0.0
	var hp := p.vitals.health
	var hurts := {}
	var lost_at := -1.0
	var sprinting := true
	var last := p.global_position
	var still := 0.0
	p.view_yaw = PI
	p.view_pitch = 0.0
	Input.action_press("move_forward")
	while t < FLEE_SECONDS and not p.dead:
		main.set("_spawn_timer", 1e9)
		if p.vitals.stamina < 3.0:
			sprinting = false
		elif p.vitals.stamina > 40.0:
			sprinting = true
		if sprinting:
			Input.action_press("sprint")
		else:
			Input.action_release("sprint")
		await tree.physics_frame
		t += dt
		if p.vitals.health < hp - 0.01:
			_hurt(hurts, hp - p.vitals.health)
		hp = p.vitals.health
		var step := _flat(p.global_position).distance_to(_flat(last))
		last = p.global_position
		still = still + dt if step < 0.005 else 0.0
		if still > 0.5:
			# Ran into something: turn aside and hop.
			p.view_yaw += 0.8
			still = 0.0
			stuck += 1
			Input.action_press("jump")
		else:
			Input.action_release("jump")
		if OS.get_cmdline_user_args().has("--pt-trace") and fmod(t, 3.0) < dt:
			print("trace t %.0f at %s ground %.1f vel %s floor %s swim %s stam %.0f" % [t, _v(p.global_position), gen.height(p.global_position.x, p.global_position.z), _v(p.velocity), p.is_on_floor(), p.get("_swimming"), p.vitals.stamina])
		var chasing := _living(band).filter(func(c: Creature) -> bool: return c.state != Creature.State.WANDER)
		if chasing.is_empty():
			if lost_at < 0.0:
				lost_at = t
		else:
			lost_at = -1.0
	_release()
	var nearest := INF
	for c in _living(band):
		nearest = minf(nearest, _flat(c.global_position).distance_to(_flat(p.global_position)))
	var escaped := not p.dead and lost_at >= 0.0
	var why := ("escaped at %.0f s" % lost_at) if escaped else ("DIED (%s)" % _hurt_line(hurts)) if p.dead else "still chased"
	var lost := 100.0 - (0.0 if p.dead else p.vitals.health)
	var line := "%-24s %5.1f s  hp lost %3.0f  ran %3.0f m  nearest %3.0f m  o2 %3.0f  hurt: %s" % [
		why, t, lost, _flat(p.global_position).distance_to(ARENA), nearest, p.vitals.oxygen, _hurt_line(hurts)]
	_clear(band)
	return {"won": escaped, "lost": lost, "t": t, "line": line}


## Whether a strike meant for the pilot lands within the parry window: a member in its wind-up, in reach
## of it (a flyer diving at it), with less than half the window left. Spitters' globs are left alone.
func _strike_due(alive: Array[Creature]) -> bool:
	for c in alive:
		if c.state != Creature.State.WINDUP or c.def.has("spit"):
			continue
		var left := float(c.def.windup) - float(c.get("_state_time"))
		var near := _flat(c.global_position).distance_to(_flat(p.global_position)) < float(c.def.reach) * Creatures.STRIKE_REACH + 1.5
		if left <= VoidCombat.PARRY_WINDOW * 0.5 and (near or c.def.get("flies", false)):
			return true
	return false


var _last_by := ""


## Health lost, put down to what the pilot says hurt it; its death clears that before we see it, so a blank
## goes to the last thing that did.
func _hurt(hurts: Dictionary, amount: float) -> void:
	var by := str(p.get("hurt_by"))
	if by == "":
		by = _last_by
	_last_by = by
	hurts[by] = float(hurts.get(by, 0.0)) + amount


func _clear(band: Array[Creature]) -> void:
	for c in band:
		if is_instance_valid(c):
			c.queue_free()


func _hurt_line(hurts: Dictionary) -> String:
	var parts := PackedStringArray()
	for k: String in hurts:
		parts.append("%s %.0f" % [k, hurts[k]])
	return ", ".join(parts) if not parts.is_empty() else "-"


func _sum(a: Array[float]) -> float:
	var s := 0.0
	for x in a:
		s += x
	return s
