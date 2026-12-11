## Run (not part of verify), in a save of its own, about 25 minutes for 6 game hours at 16x:
##   rm -f ~/.local/share/godot/app_userdata/Outhold/pt12.save
##   PT12_SPEED=16 PT12_BUDGET=21600 godot --headless --path godot -- --check=../playtest/pt_terraform --save-file=user://pt12.save
## (PT12_SPEED is the time scale, default 8; PT12_BUDGET the game seconds played after the power goal, default 4 h.)
## Playtest round PT12: terraforming pace. From a fresh Outhold put on the "heater" goal, a bot plays the
## goals heater, factory, power and blue sky and on, in real time at a high time scale (no sleeping, so
## the machines get what the grid gives by day and night): a heater first (as the goal asks, before any
## power), the miner line, two solar panels; then twice a game day it repairs what meteors knocked out, adds
## one of every terraforming machine that is open, and adds power the way the HUD asks for it (panels when
## it read LOW by day, to a peak 2.2 times the demand; batteries for 600 s of it when they ran flat at night,
## the battery's milestone handed in at a terminal). What it builds is handed to it (ledger). It stands by
## the pod, topped up every frame (creatures and the yard's walks would kill an idle bot).
## Logged to /tmp/outhold-playtest/terraform.txt: each stage's game time, TI, values and machines; every
## goal change and the goal box; the HUD's planet panel, messages and tips as they change, and how long a
## stage's message stood before another replaced it; each half-day's share of time at full power, part and
## none; knocked-out machines and how long they stood idle; a sleep test (one night slept with no power
## source, the planet put back after) and the totals.
extends RefCounted

var SPEED := float(OS.get_environment("PT12_SPEED")) if OS.get_environment("PT12_SPEED") != "" else 8.0
## Game seconds the bot plays (after the heater and the line).
var BUDGET := float(OS.get_environment("PT12_BUDGET")) if OS.get_environment("PT12_BUDGET") != "" else 4.0 * 3600.0
## A building round every half day.
const ROUND := 600.0
const ORDER := ["heater", "vent", "algae_generator", "vegetube", "tree_spreader", "heater_2", "vent_2", "fusion_heater"]

var tree: SceneTree
var out := PackedStringArray()
var ledger := {}
var _yard := Vector2i.ZERO
var _next := 0
var _terminal := ""
var _seen_msg := {}
var _stage := -1
var _goal := -1
var _goal_text := ""
var _rescues := 0
var _hurts := {}
## The message showing and since when: how long a stage's line stays up before something replaces it.
var _msg := ""
var _msg_at := 0.0
var _offline_since := {}
var _idle_total := 0.0
var _knocks := 0
## Over the current round: seconds at full power, seconds below, seconds dark (share 0).
var _full := 0.0
var _part := 0.0
var _dead := 0.0
var _low_by_day := false
var _flat_at_night := false
var _share_sum := 0.0
var _share_time := 0.0


func m() -> Main:
	return tree.current_scene as Main


func run(start: Node) -> String:
	tree = start.get_tree()
	DirAccess.make_dir_recursive_absolute("/tmp/outhold-playtest")
	for i in 1200:
		await tree.process_frame
		if m() != null and m().player != null and m().player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	await tree.create_timer(1.0).timeout
	var c := VoidBuild.cell_of(m().pod.global_position)
	_yard = Vector2i(c.x - 12, c.y + 6)
	# The sandbox starts on the heater goal, with the room the goals before it ask for taken as done.
	m().save.goal = Goals.index("heater")
	var t0 := _now()
	out.append("start: day %.2f, goal %s, planet %s" % [t0 / SkyCycle.DAY_SECONDS, Goals.LIST[m().save.goal][0], m().planet])
	Engine.time_scale = SPEED
	# 1. The heater, as the goal asks, before anything powers it.
	var f := await _put("heater", _cell())
	if f != "":
		return _end("heater: " + f)
	await _play(240.0)
	out.append("%7.0f s  one heater, no power source: heat %.1f, rate shown +%.2f/s, share %.2f, power %s" % [_now(), m().planet.get("heat", 0.0), _rate("heat"), m().power_share, _panel_line("Power")])
	# The sleep test: into the night, then a night slept with the grid dead.
	while m().sky.daylight() > 0.0:
		await _play(30.0)
	out.append("%7.0f s  night falls: heat %.1f after %.0f s with the unpowered heater" % [_now(), m().planet.get("heat", 0.0), _now() - t0])
	var before := float(m().planet.get("heat", 0.0))
	var kept: Dictionary = m().planet.duplicate()
	var slept_from := _now()
	m().pass_time(Rest.wake_at(m().sky.time, "outhold", m().sky.heat) - m().sky.time)
	out.append("%7.0f s  SLEEP TEST: %.0f s slept with no power source, heat %.1f -> %.1f (awake the same heater adds %.2f/s); planet put back" % [_now(), _now() - slept_from, before, m().planet.get("heat", 0.0), _rate("heat")])
	m().planet = kept
	# 2. The factory goal: a miner on iron, a belt, a smelter.
	f = await _line()
	if f != "":
		return _end("line: " + f)
	await _play(30.0)
	# 3. The power goal: two solar panels, as the goal's text says.
	for i in 2:
		f = await _put("solar_panel", _cell())
		if f != "":
			return _end("solar: " + f)
	await _play(30.0)
	var play_from := _now()
	# 4. Blue sky and on, a round every half day.
	while _now() - play_from < BUDGET:
		await _round()
		await _play(ROUND)
	Engine.time_scale = 1.0
	_snapshot("end")
	var machines := m().base.count_of(Terraform.MACHINES)
	out.append("end at %.0f game s (%.2f h): TI %.0f %s, %d machines %s, solar %d, batteries %d, %d meteor knocks (%.0f machine-s idle), %d hurts topped up %s; handed %s" % [_now(), _now() / 3600.0, Terraform.ti(m().planet), Terraform.stage_id(m().planet), _sum(machines), machines, _count("solar_panel"), _count("battery"), _knocks, _idle_total, _rescues, _hurts, ledger])
	out.append("mean power share over the run %.2f" % (_share_sum / maxf(1.0, _share_time)))
	return _end("")


func _end(fail: String) -> String:
	Engine.time_scale = 1.0
	if fail != "":
		out.append("FAILED: " + fail)
	print("terraform ", "\n terraform ".join(out))
	var fh := FileAccess.open("/tmp/outhold-playtest/terraform.txt", FileAccess.WRITE)
	fh.store_string("\n".join(out))
	fh.close()
	return fail


func _now() -> float:
	return m().sky.time


## Plays `seconds` of game time, watching every frame.
func _play(seconds: float) -> void:
	var until := _now() + seconds
	var last := _now()
	var next_snap := ceilf(_now() / 300.0) * 300.0
	while _now() < until:
		await tree.process_frame
		var dt := _now() - last
		last = _now()
		_keep_alive()
		if m().player.global_position.distance_to(m().pod.global_position) > 6.0:
			_stand(m().pod.global_position + Vector3(2.0, 0, 2.0))
		_watch(dt)
		if _now() >= next_snap:
			_snapshot("")
			next_snap += 300.0


## The pilot stands idle by the pod for hours while creatures come and go, and walks the yard to build:
## topped up every frame (a bot artefact, not the game's), the hurts counted by what did them.
func _keep_alive() -> void:
	var p := m().player
	if p.vitals.health < p.vitals.max_health - 0.5:
		_rescues += 1
		_hurts[p.hurt_by] = int(_hurts.get(p.hurt_by, 0)) + 1
	p.vitals.oxygen = 100.0
	p.vitals.heat = Cold.MAX
	p.vitals.health = p.vitals.max_health


func _watch(dt: float) -> void:
	var share: float = m().power_share
	_share_sum += share * dt
	_share_time += dt
	var dark: bool = m().sky.daylight() <= 0.0
	if share >= 0.999:
		_full += dt
	elif share <= 0.001:
		_dead += dt
	else:
		_part += dt
	if share < 0.999:
		if dark:
			_flat_at_night = true
		else:
			_low_by_day = true
	# Stage and goal changes.
	var st := Terraform.stage_index(m().planet)
	if st != _stage:
		if _stage >= 0:
			_log_stage(st)
		_stage = st
	if m().save.goal != _goal:
		_goal = m().save.goal
		out.append("%7.0f s  GOAL now %s" % [_now(), Goals.LIST[_goal][0] if _goal < Goals.LIST.size() else "(all)"])
	var gt: String = (m().hud.get("_goal") as Label).text
	if gt != _goal_text:
		_goal_text = gt
		out.append("%7.0f s  goal box: %s" % [_now(), gt.replace("\n", " | ")])
	var msg: String = (m().hud.get("_message") as Label).text
	if msg != _msg:
		if _msg.contains(" — "):
			out.append("%7.0f s  the stage line \"%s\" stood %.1f s before \"%s\" replaced it" % [_now(), _msg, _now() - _msg_at, msg])
		_msg = msg
		_msg_at = _now()
	for lab: String in ["_message", "_tip"]:
		var tx: String = (m().hud.get(lab) as Label).text
		if tx != "" and not _seen_msg.has(tx):
			_seen_msg[tx] = true
			out.append("%7.0f s  hud%s: %s" % [_now(), lab, tx.replace("\n", " | ")])
	# Meteors.
	for key: String in m().base.pieces:
		if m().base.is_offline(key) and not _offline_since.has(key):
			_offline_since[key] = _now()
			_knocks += 1
			out.append("%7.0f s  KNOCKED offline: %s" % [_now(), m().base.pieces[key].kind])


func _log_stage(st: int) -> void:
	var s: Array = Terraform.STAGES[st]
	var v: Dictionary = m().planet
	out.append("%7.0f s  STAGE %s (%.2f h, TI %.0f; heat %.0f pressure %.0f oxygen %.0f biomass %.0f) with %s, solar %d, batteries %d" % [_now(), s[1], _now() / 3600.0, Terraform.ti(v), v.get("heat", 0.0), v.get("pressure", 0.0), v.get("oxygen", 0.0), v.get("biomass", 0.0), m().base.count_of(Terraform.MACHINES), _count("solar_panel"), _count("battery")])


func _snapshot(tag: String) -> void:
	var v: Dictionary = m().planet
	var rates := Terraform.step({}, m().base.count_of(Terraform.MACHINES), 1.0, 1.0)
	var full := Terraform.ti(rates)
	var now_rate := full * float(m().power_share)
	var next := Terraform.stage_index(v) + 1
	var eta := ""
	if next < Terraform.STAGES.size() and full > 0.0:
		eta = ", next %s in %.0f s at full power" % [Terraform.STAGES[next][1], (float(Terraform.STAGES[next][2]) - Terraform.ti(v)) / full]
	out.append("%7.0f s  %s day %.2f light %.2f | TI %.0f (+%.2f/s now, +%.2f/s full)%s | share %.2f, supply %.0f / demand %.0f kW, battery %.0f/%.0f kJ | panel: %s" % [_now(), tag, _now() / SkyCycle.DAY_SECONDS, m().sky.daylight(), Terraform.ti(v), now_rate, full, eta, m().power_share, m().get("_supplied"), m().get("_demanded"), m().get("battery_charge"), m().get("_battery_capacity"), (m().hud.get("_planet") as Label).text.replace("\n", " / ")])


func _panel_line(head: String) -> String:
	for l: String in (m().hud.get("_planet") as Label).text.split("\n"):
		if l.begins_with(head):
			return l
	return "(none)"


## The rate the HUD shows for value `k` (at the power share).
func _rate(k: String) -> float:
	return float(Terraform.step({}, m().base.count_of(Terraform.MACHINES), 1.0, m().power_share).get(k, 0.0))


## A building round, as a player reading the HUD would.
func _round() -> void:
	var round_s := _full + _part + _dead
	out.append("%7.0f s  ROUND: last %.0f s full power %.0f%%, part %.0f%%, none %.0f%%; LOW by day %s, short at night %s" % [_now(), round_s, 100.0 * _full / maxf(1.0, round_s), 100.0 * _part / maxf(1.0, round_s), 100.0 * _dead / maxf(1.0, round_s), _low_by_day, _flat_at_night])
	# Repair what meteors knocked out.
	for key: String in _offline_since.keys():
		if m().base.pieces.has(key) and m().base.is_offline(key):
			_have(m().cost_of(LifeSupport.REPAIR_COST))
			_stand(VoidBuild.cell_centre(VoidBuild._cell_from(key)).x * Vector3(1, 0, 0) + VoidBuild.cell_centre(VoidBuild._cell_from(key)).y * Vector3(0, 0, 1) + Vector3(1.5, 0, 1.5))
			m().do_op({"op": "repair", "key": key})
			await tree.process_frame
			var idle := _now() - float(_offline_since[key])
			_idle_total += idle
			out.append("%7.0f s  repaired %s after %.0f s idle (still offline %s)" % [_now(), m().base.pieces[key].kind, idle, m().base.is_offline(key)])
		_offline_since.erase(key)
	# One more of every open terraforming machine.
	var added := PackedStringArray()
	var locked := PackedStringArray()
	for kind: String in ORDER:
		var why: String = m().call("_locked", kind)
		if why != "":
			locked.append("%s (%s)" % [kind, why])
			continue
		var f := await _put(kind, _cell())
		if f != "":
			out.append("%7.0f s  could not build %s: %s" % [_now(), kind, f])
		else:
			added.append(kind)
	# Power, as the HUD asked: panels when it read LOW by day, batteries when they ran flat at night.
	# What the grid is asked for now (the factory line and life support too), as the HUD's Power line says.
	for i in 3:
		await tree.process_frame
	var demand: float = m().get("_demanded")
	# Daylight averages under a half (SkyCycle.daylight_at), so the panels' peak must be twice the demand
	# and more to run it through a day and fill the batteries for the night.
	var panels := 0
	if _low_by_day or _flat_at_night or demand > _count("solar_panel") * Factory.SOURCES.solar_panel:
		while (_count("solar_panel") + panels) * Factory.SOURCES.solar_panel < demand * 2.2:
			panels += 1
	for i in panels:
		await _put("solar_panel", _cell())
	var batteries := 0
	if _flat_at_night:
		if m().call("_locked", "battery") != "":
			out.append("%7.0f s  battery locked: %s; handing in the milestone" % [_now(), m().call("_locked", "battery")])
			var f := await _milestone()
			if f != "":
				out.append("%7.0f s  milestone failed: %s" % [_now(), f])
		# Enough to carry the dark hours (about 580 s) at the demand now.
		while (_count("battery") + batteries) * Factory.BATTERY_KJ < demand * 600.0 and batteries < 20:
			batteries += 1
		for i in batteries:
			await _put("battery", _cell())
	out.append("%7.0f s  built %s, %d panels, %d batteries; locked: %s" % [_now(), added, panels, batteries, ", ".join(locked)])
	_full = 0.0
	_part = 0.0
	_dead = 0.0
	_low_by_day = false
	_flat_at_night = false


func _count(kind: String) -> int:
	return int(m().base.count_of({kind: 0}).get(kind, 0))


func _sum(d: Dictionary) -> int:
	var n := 0
	for k: String in d:
		n += int(d[k])
	return n


# --- Building, as the arc bot does it (checks/arc.gd) ---

func _stand(at: Vector3) -> void:
	var p := m().player
	p.global_position = Vector3(at.x, m().terrain_gen.height(at.x, at.z) + 0.3, at.z)
	p.velocity = Vector3.ZERO


func _have(items: Dictionary) -> void:
	var p := m().player
	var short := {}
	for id: String in items:
		var n := int(items[id]) - Inventory.count(p.inventory, id)
		if n > 0:
			short[id] = n
	if not short.is_empty():
		p.inventory = Inventory.merge(p.inventory, short)
		ledger = Inventory.merge(ledger, short)


func _cell() -> Vector2i:
	var c := Vector2i(_yard.x - _next % 16 * 2, _yard.y + _next / 16 * 2)
	_next += 1
	return c


func _put(kind: String, c: Vector2i, extra := {}) -> String:
	var why: String = m().call("_locked", kind)
	if why != "":
		return "%s is locked: %s" % [kind, why]
	var at := Vector3(VoidBuild.cell_centre(c).x, 0, VoidBuild.cell_centre(c).y)
	_stand(at + Vector3(2.5, 0, 2.5))
	if VoidBuild.PIECES[kind].place == "device":
		var fk := VoidBuild.key_at("floor", at)
		if not m().base.pieces.has(fk):
			var f := await _put("floor", c)
			if f != "":
				return f
	var key := VoidBuild.key_at(kind, at)
	if m().base.pieces.has(key):
		return "%s: %s is taken" % [kind, key]
	var cost: Dictionary = m().cost_of(VoidBuild.PIECES[kind].cost)
	_have(cost)
	var op := {"op": "place", "key": key, "kind": kind, "y": float(m().base.level_for(key, m().call("_cell_ground", key))), "extra": extra.merged({"dir": int(extra.get("dir", 0))})}
	var refused: String = m().validate_op(op, m().multiplayer.get_unique_id())
	if refused != "":
		return "placing %s at %s refused: %s" % [kind, key, refused]
	m().player.inventory = Inventory.pay(m().player.inventory, cost)
	_keep_alive()
	m().do_op(op)
	await tree.process_frame
	if not m().base.pieces.has(key):
		return "%s at %s didn't stand" % [kind, key]
	return ""


func _milestone() -> String:
	if _terminal == "" or not m().base.pieces.has(_terminal):
		var c := _cell()
		var f := await _put("terminal", c)
		if f != "":
			return "no terminal: %s" % f
		_terminal = VoidBuild.key_at("terminal", Vector3(VoidBuild.cell_centre(c).x, 0, VoidBuild.cell_centre(c).y))
	var was: int = m().save.milestone
	_have(Milestones.remaining(was, m().save.milestone_paid))
	var at := m().base.get("_nodes")[_terminal] as Node3D
	_stand(at.global_position + Vector3(1.5, 0, 1.5))
	m().call("_use_factory", _terminal)
	var panel: ChoicePanel = m().choices
	panel.picked.emit("terminal:hand_in")
	panel.close()
	await tree.process_frame
	if m().save.milestone <= was:
		return "handing in milestone %d didn't finish it" % (was + 1)
	out.append("%7.0f s  milestone %d handed in" % [_now(), m().save.milestone])
	return ""


func _line() -> String:
	var gen := m().terrain_gen
	var at := Vector2.ZERO
	var pod := m().pod.global_position
	var best := INF
	for cx in range(-4, 4):
		for cz in range(-4, 4):
			for n: Dictionary in Nodes.in_cell(gen, cx, cz):
				var d := Vector2(n.x, n.z).distance_to(Vector2(pod.x, pod.z))
				if n.kind == "iron" and d < best:
					best = d
					at = Vector2(n.x, n.z)
	if best == INF:
		return "no iron deposit near the pod"
	var c := VoidBuild.cell_of(Vector3(at.x + 3.0, 0, at.y))
	for i: int in 3:
		var kind: String = ["miner", "belt", "smelter_m"][i]
		var extra := {"dir": 1}
		if kind == "miner":
			extra["ore"] = "iron_ore"
		if kind == "smelter_m":
			extra["recipe"] = "iron_ingot"
		var f := await _put(kind, Vector2i(c.x + i, c.y), extra)
		if f != "":
			return f
	return ""
