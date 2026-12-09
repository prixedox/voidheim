## Crash to ending (v14 P1): a bot plays the whole arc on a fresh world, goal by goal (Goals.LIST, as
## Arc.PLAN says), through the game's own actions: swings, crafting, placing ops, the milestone terminal,
## sleeping in its bed to pass the nights the terraforming takes, the guardian's rite and fight, ship ops,
## travel, the cargo pad, the vaults' terminals and the Beacon's hand-ins. After each play the game's own
## goal tracker must move on; the bot never writes the goal. It ends when the Beacon is lit and the
## ending tells of it. What it was handed rather than mining is printed as a ledger.
## Plays in a save of its own: `godot --headless --path . -- --check=arc --save-file=user://arc.save`.
extends RefCounted

var tree: SceneTree
var ledger := {}
var nights := 0
## Where the bot builds: a yard beside the pod, filled cell by cell.
var _yard := Vector2i.ZERO
var _next := 0
var _terminal := ""
var _bed := ""


var _pace: Pacing


func _model() -> Pacing:
	if _pace == null:
		_pace = Pacing.run()
	return _pace


func m() -> Main:
	return tree.current_scene as Main


func run(start: Node) -> String:
	tree = start.get_tree()
	if Main.save_path == Main.SAVE_PATH:
		print("arc: plays only in a save of its own (-- --save-file=user://arc.save); skipped")
		return ""
	await _ready_scene()
	if m().save.goal != 0 or not m().base.pieces.is_empty():
		# Start fresh: a new world in this check's own save.
		DirAccess.remove_absolute(Main.save_path)
		tree.reload_current_scene()
		for i in 30:
			await tree.process_frame
		await _ready_scene()
	var c := VoidBuild.cell_of(m().pod.global_position)
	_yard = Vector2i(c.x - 12, c.y + 6)
	var started := Time.get_ticks_msec()
	for i in Goals.LIST.size():
		var id: String = Goals.LIST[i][0]
		if m().save.goal > i:
			continue
		var t0 := Time.get_ticks_msec()
		var said: String = await call("_" + str(Arc.plan(id).do), Arc.plan(id))
		if said.begins_with("!"):
			return "goal %s (%d): %s" % [id, i + 1, said.trim_prefix("!")]
		for w in 50:
			if m().save.goal > i:
				break
			await tree.create_timer(0.1).timeout
		if m().save.goal <= i:
			return "goal %s (%d) not met after playing it (%s); goal state %s" % [id, i + 1, said, _brief_state()]
		# v14 P2: the game clock at each goal and what was handed so far, for comparing with sim/pacing.gd.
		print("arc goal %d %s: %s (%.1f s, night %d, game %.2f h, handed %s)" % [i + 1, id, said, (Time.get_ticks_msec() - t0) / 1000.0, nights, m().sky.time / 3600.0, ledger])
		# The planet's stages in step with the pacing model (sim/pacing.gd), which the game's numbers are tuned by.
		if Arc.plan(id).do == "terraform":
			var model_h := _model().at("goal", id) / 3600.0
			if Arc.off_pace(model_h, m().sky.time / 3600.0):
				return "goal %s met at %.2f h of game time; the pacing model has it at %.2f h" % [id, m().sky.time / 3600.0, model_h]
	if not (m().call("_ending") as String).contains("THE BEACON IS LIT"):
		return "every goal met but the ending doesn't tell of the Beacon"
	print("arc: crash to ending in %.0f s, %d nights slept; handed %s" % [(Time.get_ticks_msec() - started) / 1000.0, nights, ledger])
	return ""


func _ready_scene() -> void:
	for i in 900:
		await tree.process_frame
		var s := m()
		if s != null and s.player != null and s.player.process_mode != Node.PROCESS_MODE_DISABLED:
			return


func _brief_state() -> String:
	var s: Dictionary = m().call("_goal_state")
	return "built %s, stations %s, planet %s, body %s, defeated %s" % [s.built, s.stations, s.planet, s.body, s.defeated]


func _stand(at: Vector3) -> void:
	var p := m().player
	if p.piloting != null:
		return
	# Up out of bed or a chair first, as a player moving would be.
	if p.seated != "":
		p.get_up()
	p.global_position = Vector3(at.x, m().terrain_gen.height(at.x, at.z) + 0.3, at.z)
	p.velocity = Vector3.ZERO


## Have at least `items` in the pack, handed over (and written in the ledger) where short.
func _have(items: Dictionary) -> void:
	var p := m().player
	var short := {}
	for id: String in items:
		var n := int(items[id]) - Inventory.count(p.inventory, id)
		if n > 0:
			short[id] = n
	if not short.is_empty():
		p.inventory = Inventory.merge(p.inventory, short)
		ledger = Arc.handed(ledger, short)


## The next free cell of the yard, laid out in rows of ten.
func _cell() -> Vector2i:
	var c := Vector2i(_yard.x + _next % 10 * 2, _yard.y + _next / 10 * 2)
	_next += 1
	return c


## Puts down `kind` at cell `c` (a floor first under a device) through the place op, paying its cost
## and finishing milestones first where it is locked behind one. "" when it stands, else why not.
func _put(kind: String, c: Vector2i, extra := {}) -> String:
	var why: String = m().call("_locked", kind)
	while why.contains("Milestone"):
		var fail := await _milestone()
		if fail != "":
			return fail
		why = m().call("_locked", kind)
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
	m().do_op(op)
	await tree.process_frame
	if not m().base.pieces.has(key):
		return "%s at %s didn't stand" % [kind, key]
	return ""


## Hands the next milestone's parts in at the terminal (placing it the first time).
func _milestone() -> String:
	if _terminal == "" or not m().base.pieces.has(_terminal):
		var c := _cell()
		var f := await _put("terminal", c)
		if f != "":
			return "no terminal: %s" % f
		_terminal = VoidBuild.key_at("terminal", Vector3(VoidBuild.cell_centre(c).x, 0, VoidBuild.cell_centre(c).y))
	var was: int = m().save.milestone
	if was >= Milestones.TIERS.size():
		return "every milestone done and still locked"
	_have(Milestones.remaining(was, m().save.milestone_paid))
	var at := m().base.get("_nodes")[_terminal] as Node3D
	_stand(at.global_position + Vector3(1.5, 0, 1.5))
	m().call("_use_factory", _terminal)
	var panel: ChoicePanel = m().choices
	panel.picked.emit("terminal:hand_in")
	panel.close()
	await tree.process_frame
	if m().save.milestone <= was:
		return "handing in milestone %d didn't finish it (paid %s)" % [was + 1, m().save.milestone_paid]
	return ""


## A day played out (the clock to evening, Main.pass_time) and a night slept in the bed.
func _night() -> void:
	var sky := m().sky
	var dusk := SkyCycle.DAY_SECONDS * 0.8
	var into := fmod(sky.time, SkyCycle.DAY_SECONDS)
	if into < dusk:
		m().pass_time(dusk - into)
	m().call("_use_bed", _bed)
	if m().save.bed == _bed:
		m().call("_sleep")
		nights += 1
	for f in 3:
		await tree.process_frame


func _mine(_p: Dictionary) -> String:
	var nodes: NodeField = m().nodes
	var p := m().player
	var broke := 0
	for want: String in ["rock", "rock", "iron"]:
		var target: StaticBody3D = null
		for body: Node in nodes.get_children():
			if body.get_meta("kind") == want and not nodes.mined.has(body.get_meta("node_id")):
				if target == null or (body as Node3D).global_position.distance_to(p.global_position) < target.global_position.distance_to(p.global_position):
					target = body
		if target == null:
			continue
		var id: String = target.get_meta("node_id")
		var to := target.global_position
		_stand(to + Vector3(to.x - p.global_position.x, 0, to.z - p.global_position.z).normalized() * -2.0)
		var look := to - p.global_position
		p.view_yaw = atan2(-look.x, -look.z)
		p.view_pitch = -0.35
		for f in 20:
			await tree.physics_frame
		for swing in 25:
			p.vitals.stamina = p.vitals.max_stamina
			p.call("_try_swing")
			await tree.create_timer(0.8).timeout
			if nodes.mined.has(id):
				broke += 1
				break
	if Inventory.count(p.inventory, "iron_ore") < 2:
		# No iron deposit near the pod: the bot carries what a deposit farther out would give.
		_have({"iron_ore": 2})
	return "broke %d nodes, pack %s" % [broke, p.inventory]


func _kit(plan: Dictionary) -> String:
	var kit: String = plan.kit
	_have(m().cost_of(Recipes.DEFS[kit]["in"]))
	m().call("_on_craft", kit)
	if Inventory.count(m().player.inventory, kit) < 1:
		return "!crafting %s gave none" % kit
	var c := _cell()
	_stand(Vector3(VoidBuild.cell_centre(c).x, 0, VoidBuild.cell_centre(c).y + 4.0))
	m().player.view_yaw = 0.0
	m().call("_on_place", kit)
	await tree.process_frame
	if Inventory.count(m().player.inventory, kit) > 0:
		return "!%s wasn't placed" % kit
	return "placed %s" % kit


func _smelt(_p: Dictionary) -> String:
	var placed := await _kit({"kit": "smelter_kit"})
	if placed.begins_with("!"):
		return placed
	_have(m().cost_of(Recipes.DEFS["iron_ingot"]["in"]))
	m().call("_on_craft", "iron_ingot")
	return "%s, smelted: %d ingots" % [placed, Inventory.count(m().player.inventory, "iron_ingot")]


## A 2 × 2 room with an airlock, an oxygen generator and a bed.
func _room(_p: Dictionary) -> String:
	var c := Vector2i(_yard.x, _yard.y - 6)
	var keys := []
	for dx in 2:
		for dz in 2:
			keys.append(["cell:%d:%d" % [c.x + dx, c.y + dz], "floor"])
			keys.append(["roof:%d:%d" % [c.x + dx, c.y + dz], "roof"])
		keys.append(["h:%d:%d" % [c.x + dx, c.y], "wall"])
		keys.append(["h:%d:%d" % [c.x + dx, c.y + 2], "wall"])
	keys.append(["v:%d:%d" % [c.x, c.y], "wall"])
	keys.append(["v:%d:%d" % [c.x, c.y + 1], "wall"])
	keys.append(["v:%d:%d" % [c.x + 2, c.y], "wall"])
	keys.append(["v:%d:%d" % [c.x + 2, c.y + 1], "airlock"])
	keys.append(["device:%d:%d" % [c.x, c.y], "o2_generator"])
	keys.append(["device:%d:%d" % [c.x + 1, c.y + 1], "bed"])
	_stand(Vector3(VoidBuild.cell_centre(c + Vector2i(1, 1)).x, 0, VoidBuild.cell_centre(c + Vector2i(1, 1)).y))
	var y := float(m().base.level_for("cell:%d:%d" % [c.x, c.y], m().call("_cell_ground", "cell:%d:%d" % [c.x, c.y])))
	for k: Array in keys:
		var cost: Dictionary = m().cost_of(VoidBuild.PIECES[k[1]].cost)
		_have(cost)
		var op := {"op": "place", "key": k[0], "kind": k[1], "y": y, "extra": {"dir": 0}}
		var refused: String = m().validate_op(op, m().multiplayer.get_unique_id())
		if refused != "":
			return "!placing %s at %s refused: %s" % [k[1], k[0], refused]
		m().player.inventory = Inventory.pay(m().player.inventory, cost)
		m().do_op(op)
	await tree.process_frame
	_bed = "device:%d:%d" % [c.x + 1, c.y + 1]
	var inside := Vector3(VoidBuild.cell_centre(c).x, y + 0.5, VoidBuild.cell_centre(c).y)
	return "room of %d pieces, air inside %s" % [keys.size(), m().base.breathable(inside)]


func _build(plan: Dictionary) -> String:
	for kind: String in plan.build:
		var f := await _put(kind, _cell())
		if f != "":
			return "!" + f
	return "built %s" % [plan.build]


## A miner on an iron deposit, a belt into a smelter.
func _line(_p: Dictionary) -> String:
	var gen := m().terrain_gen
	var at := Vector2.ZERO
	var pod := m().pod.global_position
	var best := INF
	var pc := VoidBuild.cell_of(pod)
	for cx in range(-4, 4):
		for cz in range(-4, 4):
			for n: Dictionary in Nodes.in_cell(gen, cx, cz):
				var d := Vector2(n.x, n.z).distance_to(Vector2(pod.x, pod.z))
				if n.kind == "iron" and d < best:
					best = d
					at = Vector2(n.x, n.z)
	if best == INF:
		return "!no iron deposit near the pod"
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
			return "!" + f
	return "line at %s (%.0f m from the pod)" % [c, best]


## Builds what terraforming machines are open and sleeps nights until the planet reaches the stage.
func _terraform(plan: Dictionary) -> String:
	var stage: String = plan.stage
	if _bed == "":
		return "!no bed to sleep the nights in"
	var start := nights
	while not Terraform.reached(_outhold_planet(), stage):
		if nights - start >= Arc.MOST_NIGHTS:
			return "!%d nights and still short of %s: planet %s, machines %s" % [Arc.MOST_NIGHTS, stage, _outhold_planet(), m().base.count_of(Terraform.MACHINES)]
		for kind: String in Arc.TERRAFORMERS:
			if (m().call("_locked", kind) as String) != "":
				continue
			for n in Arc.PER_NIGHT:
				var f := await _put(kind, _cell())
				if f != "":
					return "!" + f
		await _night()
	return "reached %s after %d nights, %d machines" % [stage, nights - start, m().base.count_of(Terraform.MACHINES).values().reduce(func(a: int, b: int) -> int: return a + b, 0)]


func _outhold_planet() -> Dictionary:
	return m().call("_goal_state").planet


func _boss(plan: Dictionary) -> String:
	var name: String = plan.boss
	var altar: Altar = m().altars.get(name)
	if altar == null:
		return "!no altar for %s" % name
	var p := m().player
	_stand(altar.global_position + Vector3(2.5, 0, 0))
	for f in 60:
		await tree.process_frame
	if not altar.is_awake():
		return "!the %s's lair isn't awake at %s" % [name, _outhold_planet()]
	_have({"cobalt_blade": 1})
	m().call("interact")
	var rite: String = m().get("rite_boss")
	await tree.create_timer(Bosses.RITE + 0.5).timeout
	var boss: Creature = m().boss
	if boss == null:
		return "!the rite brought no %s (rite %s, pilot %.1f m from the altar, hint %s)" % [name, rite, p.global_position.distance_to(altar.global_position), m().hud.get("_hint").text if m().hud.get("_hint") else "?"]
	var blows := 0
	while is_instance_valid(boss) and boss.state != Creature.State.DEAD and blows < 120:
		var to := boss.global_position - p.global_position
		p.view_yaw = atan2(-to.x, -to.z)
		if Vector2(to.x, to.z).length() > 2.5:
			_stand(boss.global_position - Vector3(to.x, 0, to.z).normalized() * 2.4)
		p.vitals.health = p.vitals.max_health
		p.vitals.stamina = p.vitals.max_stamina
		p.call("_try_swing")
		blows += 1
		await tree.create_timer(0.75).timeout
	if is_instance_valid(boss) and boss.state != Creature.State.DEAD:
		return "!the %s stands after %d blows" % [name, blows]
	return "%s down in %d blows" % [name, blows]


## A cockpit and a thruster through the ship ops, by the yard.
func _ship(_p: Dictionary) -> String:
	var thruster := ""
	for kind: String in ["hydrogen_thruster", "atmo_thruster", "ion_thruster"]:
		while Milestones.ship_tier_of(kind) > m().save.milestone:
			var f := await _milestone()
			if f != "":
				return "!" + f
		thruster = kind
		break
	var c := _cell()
	var at := Vector3(VoidBuild.cell_centre(c).x, 0, VoidBuild.cell_centre(c).y)
	at.y = m().terrain_gen.height(at.x, at.z) + 3.0
	_stand(at + Vector3(3, 0, 0))
	var me := m().multiplayer.get_unique_id()
	var before: int = m().ships.size()
	var blocks := [["cockpit", [0, 0, 0], 4], [thruster, [0, -1, 0], 3], ["hydrogen_tank", [1, 0, 0], 4]]
	var sid := 0
	for b: Array in blocks:
		while Milestones.ship_tier_of(b[0]) > m().save.milestone:
			var f := await _milestone()
			if f != "":
				return "!" + f
		_have(m().cost_of(Ship.BLOCKS[b[0]].cost))
		var op := {"op": "ship_place", "sid": sid, "cell": b[1], "kind": b[0], "dir": b[2], "at": at, "yaw": 0.0}
		var refused: String = m().validate_op(op, me)
		if refused != "":
			return "!placing %s refused: %s" % [b[0], refused]
		m().player.inventory = Inventory.pay(m().player.inventory, m().cost_of(Ship.BLOCKS[b[0]].cost))
		m().do_op(op)
		await tree.process_frame
		if sid == 0:
			if m().ships.size() <= before:
				return "!the cockpit made no ship"
			sid = (m().ships[-1] as ShipBody).sid
	return "ship %d: cockpit, %s, tank" % [sid, thruster]


## Boards the ship, climbs past the escape height and flies.
func _travel(plan: Dictionary) -> String:
	return await _fly(str(plan.to))


func _fly(dest: String) -> String:
	if m().save.body == dest:
		return "already on %s" % dest
	var from: String = m().save.body
	var sb: ShipBody = null
	for s: ShipBody in m().ships:
		if is_instance_valid(s):
			sb = s
	if sb == null:
		return "!no ship to fly"
	var p := m().player
	if p.piloting == null:
		p.board(sb)
		await tree.physics_frame
	# The climb is flying, not what's being proven: up past the escape height, the trip's fuel aboard.
	sb.global_position.y = m().terrain_gen.height(sb.global_position.x, sb.global_position.z) + SolarSystem.ESCAPE_ALTITUDE + 60.0
	var fuel := SolarSystem.trip_fuel(from, dest) + 50.0
	if sb.h2 < fuel:
		ledger = Arc.handed(ledger, {"h2": int(fuel - sb.h2)})
		sb.h2 = fuel
	m().call("travel", dest)
	for i in 60:
		await tree.process_frame
	await _ready_scene()
	if m().save.body != dest:
		return "!the trip to %s left the pilot on %s" % [dest, m().save.body]
	# Down to the ground and out of the seat, so the bot can walk and build here.
	var here := m().player
	if here.piloting != null:
		var ship := here.piloting
		ship.global_position.y = m().terrain_gen.height(ship.global_position.x, ship.global_position.z) + 3.0
		m().call("interact")
		for f in 10:
			await tree.physics_frame
		if here.piloting != null:
			here.leave_ship()
	_yard = VoidBuild.cell_of(here.global_position) + Vector2i(4, 4)
	_next = 0
	_terminal = ""
	return "%s to %s" % [from, dest]


## A landing pad sent off with cargo and hydrogen cells, then home.
func _cargo(_p: Dictionary) -> String:
	var c := _cell()
	var dest := "outhold" if m().save.body != "outhold" else "cinder"
	var f := await _put("landing_pad", c, {"dir": 0, "dest": dest})
	if f != "":
		return "!" + f
	var pad: Dictionary = m().factory.machines[c]
	pad.input = {"iron_ingot": Logistics.FULL_LOAD, "hydrogen_cell": Logistics.cells_for(m().save.body, dest)}
	ledger = Arc.handed(ledger, pad.input)
	for i in 10:
		await tree.process_frame
	if m().save.shipments.is_empty():
		return "!the loaded pad sent nothing: %s" % [pad]
	var sent := "rocket to %s" % dest
	var home := await _fly("outhold")
	return "%s; %s" % [sent, home]


## Every world with a Holder record: down each vault's hatch to its terminal, then home.
func _records(_p: Dictionary) -> String:
	var read := 0
	for world: String in Arc.record_worlds():
		var f := await _fly(world)
		if f.begins_with("!"):
			return f
		for v: Dictionary in m().vaults:
			if str(v.record) == "" or m().save.logs.has(v.record):
				continue
			_stand(Vector3(v.x + 1.0, 0, v.z))
			for i in 30:
				await tree.process_frame
			m().call("interact")
			if (m().call("_in_vault") as Dictionary).is_empty():
				return "!the hatch of vault %s on %s didn't take the pilot down" % [v.id, world]
			m().player.global_position = Vaults.terminal(v) + Vector3(-1.2, 0.3, 0)
			await tree.physics_frame
			m().call("interact")
			if not m().save.logs.has(v.record):
				return "!vault %s's terminal on %s gave no record" % [v.id, world]
			read += 1
			m().player.global_position = Vaults.ladder(v) + Vector3(1.2, 0.3, 0)
			await tree.physics_frame
			m().call("interact")
			for i in 10:
				await tree.process_frame
	var missing := HolderLogs.RECORDS.keys().filter(func(id: String) -> bool: return not m().save.logs.has(id))
	if not missing.is_empty():
		return "!after every world's vaults, records %s are still missing" % [missing]
	return "read %d records" % read


func _beacon(_p: Dictionary) -> String:
	if m().save.body != "outhold":
		var f := await _fly("outhold")
		if f.begins_with("!"):
			return f
	var c := _cell()
	var f := await _put("beacon", c)
	if f != "":
		return "!" + f
	var key := VoidBuild.key_at("beacon", Vector3(VoidBuild.cell_centre(c).x, 0, VoidBuild.cell_centre(c).y))
	for i in Beacon.PHASES.size():
		_have(Beacon.PHASES[i].cost)
		m().call("_use_factory", key)
		m().choices.picked.emit("beacon:hand_in")
		m().choices.close()
		await tree.process_frame
		if m().save.beacon != i + 1:
			return "!handing in Beacon phase %d left it at %d" % [i + 1, m().save.beacon]
	return "lit after %d phases" % Beacon.PHASES.size()
