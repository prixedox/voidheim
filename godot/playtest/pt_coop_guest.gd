## The guest's side of playtest round PT16 (see pt_coop.gd for how to run the pair and what it plays).
## The guest mines beside the host, builds its half of the room, crafts at the host's fabricator from the
## host's chest, sets a smelter down, fights the band, dies and picks up the host's pack, flies the host's
## ship, and leaves and rejoins. Its notes go to /tmp/outhold-playtest/pt_coop_guest.txt for the host's report.
extends "res://playtest/pt_coop.gd"

var start_scene: Node


func run(main: Node) -> String:
	tree = main.get_tree()
	side = "guest"
	other = "host"
	t0 = Time.get_ticks_msec() / 1000.0
	start_scene = main
	if not await join_world(main):
		write("pt_coop_guest")
		return "never got the host's world"
	say("joined as peer %d, key %d, at %s, pack %s" % [m().multiplayer.get_unique_id(), Net.game_key, arr(p().global_position), p().inventory])
	await sync("joined")
	await check("joined")
	await mine_step()
	await room_step()
	await craft_step()
	await band_step()
	await death_step()
	await ship_step()
	await save_step()
	say("end: %d bot set-downs" % stuck)
	write("pt_coop_guest")
	await sync("end")
	await settle(1.0)
	return ""


## Wait for the host's world to arrive and the scene to reload on it, and for the pilot to wake there.
func join_world(was: Node) -> bool:
	for i in 2400:
		await settle(0.05)
		if Net.joined and tree.current_scene != was and tree.current_scene is Main:
			break
	if not Net.joined or tree.current_scene == was:
		return false
	await wait_awake()
	for i in 400:
		await settle(0.05)
		if p().is_on_floor() and Net.game_key != 0:
			break
	return true


func check(step_name: String) -> void:
	await settle(2.0)
	await sync(step_name + "_digest", digest())


func mine_step() -> void:
	var plan: Variant = await sync("mine_plan")
	# Both at the rock before either swings, so both work on it together.
	var rock := node_body(plan.shared)
	if rock != null:
		await walk_to(rock.global_position, 2.2)
	await sync("at_rock")
	var before := p().inventory.duplicate()
	var r: Array = await mine(plan.shared)
	say("mine: shared rock, %d swings, broke it myself %s, got %s" % [r[0], r[1], inv_delta(before, p().inventory)])
	before = p().inventory.duplicate()
	r = await mine(plan.guest)
	say("mine: my own rock, %d swings, broke it %s, got %s" % [r[0], r[1], inv_delta(before, p().inventory)])
	await sync("mine_done")
	await check("mine")


func room_step() -> void:
	p().inventory = Inventory.merge(p().inventory, {"stone": 60})
	var gen: TerrainGen = m().terrain_gen
	var plan: Variant = await sync("room_plan")
	var room := Vector2i(int(plan.room[0]), int(plan.room[1]))
	var stone := Inventory.count(p().inventory, "stone")
	for cell: Vector2i in [room + Vector2i(0, 1), room + Vector2i(1, 1)]:
		var key := "cell:%d:%d" % [cell.x, cell.y]
		var mid := VoidBuild.cell_centre(cell)
		var point := Vector3(mid.x, gen.height(mid.x, mid.y), mid.y)
		say("room: floor %s: %s" % [key, await build("floor", key, point, point + Vector3(0, 0, 4))])
	await sync("floors_done")
	await settle(1.0)
	var race := "h:%d:%d" % [room.x, room.y]
	var rp := Vector3(room.x * 2.0 + 1.0, 0, room.y * 2.0 + 0.25)
	rp.y = gen.height(rp.x, rp.z) + 0.15
	await walk_to(rp + Vector3(-1.5, 0, -3.5), 0.8)
	m().set("_build_kind", "wall")
	await aim_at(rp)
	var aimed: String = m().call("_aimed_key")
	var s0 := Inventory.count(p().inventory, "stone")
	await sync("race_ready")
	await sync("race_go")
	if m().call("_aimed_key") != race:
		await aim_at(rp)
	aimed = m().call("_aimed_key")
	var placed: bool = m().call("place_aimed") if aimed == race else false
	await settle(1.5)
	say("room: race for wall %s (aimed %s): place_aimed %s, stone %d -> %d, wall stands %s" % [race, aimed, placed, s0, Inventory.count(p().inventory, "stone"), m().base.pieces.has(race)])
	for edge: Array in [["h", 1, 0], ["h", 0, 2], ["h", 1, 2]]:
		var key := "h:%d:%d" % [room.x + edge[1], room.y + edge[2]]
		var inside := -0.25 if edge[2] == 2 else 0.25
		var point := Vector3((room.x + edge[1]) * 2.0 + 1.0, 0, (room.y + edge[2]) * 2.0 + inside)
		point.y = gen.height(point.x, point.z) + 0.15
		say("room: wall %s: %s" % [key, await build("wall", key, point, point + Vector3(0, 0, -3.5 if edge[2] == 0 else 3.5))])
	say("room: I spent %d stone" % (stone - Inventory.count(p().inventory, "stone")))
	await sync("room_done")
	await check("room")


func craft_step() -> void:
	var got: Variant = await sync("chest")
	var key: String = got.chest
	await settle(0.5)
	var fab: Array = m().stations.filter(func(s: Station) -> bool: return s.kind == "fabricator")
	if fab.is_empty():
		say("craft: no fabricator here")
		await sync("smelter_placed")
		await sync("craft_done")
		await check("craft")
		return
	var at: Vector3 = (fab[0] as Station).global_position
	await walk_to(at, 2.5)
	# Ten stone short of a smelter kit: the rest is in the host's chest.
	p().inventory["stone"] = 10
	p().inventory = Inventory.merge(p().inventory, {"iron_ore": 6})
	var before := p().inventory.duplicate()
	var chest: Dictionary = m().call("_machine_at", key)
	say("craft: at the host's fabricator; chest %s holds %s here, stations in reach %s" % [key, chest.get("input"), m().stations_near(p().global_position)])
	m().call("_on_craft", "smelter_kit")
	for i in 100:
		await settle(0.05)
		if Inventory.count(p().inventory, "smelter_kit") > 0:
			break
	say("craft: smelter kit at the host's fabricator: %s; chest now %s" % [inv_delta(before, p().inventory), (m().call("_machine_at", key) as Dictionary).get("input")])
	if Inventory.count(p().inventory, "smelter_kit") == 0:
		await sync("smelter_placed")
	else:
		p().view_yaw = PI * 0.5
		await tree.physics_frame
		m().call("_on_place", "smelter_kit")
		await settle(1.0)
		var sm: Array = m().stations.filter(func(s: Station) -> bool: return s.kind == "smelter")
		say("craft: set the smelter down: here %s" % [sm.map(func(s: Station) -> Array: return arr(s.global_position))])
		await sync("smelter_placed", {"at": arr((sm[0] as Station).global_position)} if not sm.is_empty() else {})
	await sync("craft_done")
	await check("craft")


func band_step() -> void:
	await sync("band_ready")
	await sync("band_go")
	sample("band")
	var start := now()
	var hp := p().vitals.health
	var swings := 0
	var seen := 0
	while now() - start < 60.0:
		var living := m().remote_creatures.values().filter(func(c: Creature) -> bool: return is_instance_valid(c) and c.state != Creature.State.DEAD)
		seen = maxi(seen, living.size())
		if living.is_empty() and now() - start > 3.0:
			break
		if living.is_empty():
			await tree.physics_frame
			continue
		living.sort_custom(func(a: Creature, b: Creature) -> bool: return a.global_position.distance_to(p().global_position) < b.global_position.distance_to(p().global_position))
		var target: Creature = living[0]
		if target.global_position.distance_to(p().global_position) > 2.5:
			var d := target.global_position - p().global_position
			p().view_yaw = atan2(-d.x, -d.z)
			Input.action_press("move_forward")
			await tree.physics_frame
			continue
		release()
		var cam := p().camera
		var d := (target.global_position + Vector3(0, 0.4, 0) - cam.global_position).normalized()
		p().view_yaw = atan2(-d.x, -d.z)
		p().view_pitch = asin(clampf(d.y, -1.0, 1.0))
		await tree.physics_frame
		p().call("_try_swing")
		swings += 1
		for i in 20:
			await tree.physics_frame
			if float(p().get("_swing_cooldown")) <= 0.0 and i > 10:
				break
	release()
	say("band: %.0f s, saw %d, %d swings, hp %.0f -> %.0f (last hurt by '%s'), dead %s, pack %s" % [now() - start, seen, swings, hp, p().vitals.health, p().hurt_by, p().dead, p().inventory])
	sampling = false
	await sync("band_done")
	await check("band")


func death_step() -> void:
	await sync("host_away")
	p().inventory = Inventory.merge(p().inventory, {"ice": 5})
	var held := p().inventory.duplicate()
	await settle(0.5)
	p().receive_hit(10000.0, p().global_position + Vector3(1, 0, 0), "crawler")
	await settle(1.0)
	var mine := m().caches.filter(func(c: Cache) -> bool: return is_instance_valid(c) and c.owner_key == Net.game_key)
	say("death: I fell holding %s; kept %s; my pack here %s" % [held, p().inventory, mine.map(func(c: Cache) -> Array: return [c.pid, c.items])])
	await settle(3.0)
	await sync("guest_dead")
	await sync("guest_pack_taken")
	await check("guest_death")
	var h := Net.others[1].pos as Vector3
	await walk_to(h + (p().global_position - h).normalized() * 8.0 + Vector3(0.1, 0, 0), 1.0)
	await sync("guest_away")
	var hp: Variant = await sync("host_dead")
	await settle(1.0)
	var pack: Cache = m().call("_pack", int(hp.pid)) if hp != null else null
	if pack == null:
		say("death: the host's pack %s isn't here" % [hp])
	else:
		var before := p().inventory.duplicate()
		var items := pack.items.duplicate()
		var pid := pack.pid
		await walk_to(pack.global_position, 0.8)
		await settle(1.5)
		say("death: walked onto the host's pack %s: got %s; pack gone here %s" % [items, inv_delta(before, p().inventory), m().call("_pack", pid) == null])
	await sync("host_pack_taken")
	await check("host_death")


func ship_step() -> void:
	var built: Variant = await sync("ship_built")
	sample("ship")
	await settle(1.0)
	var sb: ShipBody = m().call("_ship", int(built.sid))
	if sb == null:
		say("ship: the host's ship %s isn't here" % [built])
	else:
		await walk_to(sb.global_position, 3.0)
		m().do_op({"op": "board", "sid": sb.sid})
		for i in 60:
			await settle(0.05)
			if p().piloting == sb:
				break
		var y0 := sb.global_position.y
		Input.action_press("jump")
		await settle(3.0)
		Input.action_release("jump")
		await settle(1.0)
		say("ship: boarded %s, climbed %.1f m" % [p().piloting == sb, sb.global_position.y - y0])
		m().do_op({"op": "unboard", "sid": sb.sid})
		for i in 60:
			await settle(0.05)
			if p().piloting == null:
				break
		var gen: TerrainGen = m().terrain_gen
		p().velocity = Vector3.ZERO
		p().global_position = Vector3(p().global_position.x, gen.height(p().global_position.x, p().global_position.z) + 0.3, p().global_position.z)
		await settle(2.0)
		say("ship: left it (piloting %s), ship at %s" % [p().piloting, arr(sb.global_position)])
	sampling = false
	await sync("ship_flown")
	await check("ship")


func save_step() -> void:
	await sync("saved")
	var held := p().inventory.duplicate()
	var key := Net.game_key
	var at := Net.joined_at
	var was := tree.current_scene
	Net.leave()
	say("save: left the host holding %s" % [held])
	await sync("left")
	await settle(1.0)
	Net.join(at.rsplit(":", true, 1)[0], int(at.rsplit(":", true, 1)[1]))
	if not await join_world(was):
		say("save: never got back in")
		await sync("rejoined")
		return
	say("save: back in as key %d (was %d); pack %s" % [Net.game_key, key, "kept" if p().inventory == held else "CHANGED: %s" % inv_delta(held, p().inventory)])
	await sync("rejoined")
	await check("rejoin")
