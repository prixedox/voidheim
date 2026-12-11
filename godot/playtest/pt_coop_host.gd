## The host's side of playtest round PT16 (see pt_coop.gd for how to run the pair and what it plays).
## The host picks the rocks and the room, sets down the fabricator and the chest, raises the crawler band,
## builds the ship, saves, and compares its copy of the world with the guest's after every step.
extends "res://playtest/pt_coop.gd"

var guest := 0


func run(main: Node) -> String:
	tree = main.get_tree()
	side = "host"
	other = "guest"
	t0 = Time.get_ticks_msec() / 1000.0
	DirAccess.make_dir_recursive_absolute(DIR)
	await wait_awake()
	# No wild creatures: the band is the only one, so every creature compared is one the round raised.
	m().set("_spawn_timer", 1.0e9)
	for i in 2400:
		await tree.create_timer(0.05).timeout
		if not Net.others.is_empty() and (m().get("_puppets") as Dictionary).size() == 1:
			break
	if Net.others.is_empty():
		return "no guest came"
	guest = Net.others.keys()[0]
	say("guest peer %d (key %d) joined; I am at %s, pack %s" % [guest, Net.key_of(guest), arr(p().global_position), p().inventory])
	await sync("joined")
	await check("joined")
	await mine_step()
	await room_step()
	await craft_step()
	await band_step()
	await death_step()
	await ship_step()
	await save_step()
	await sync("end")
	# The guest's own notes, after mine.
	var g := "/tmp/outhold-playtest/pt_coop_guest.txt"
	for i in 200:
		if FileAccess.file_exists(g):
			break
		await settle(0.1)
	out.append("")
	out.append("---- the guest's side ----")
	if FileAccess.file_exists(g):
		out.append(FileAccess.get_file_as_string(g))
	say("end: %d divergences over %d compares, %d bot set-downs" % [divergences, compares, stuck])
	write("pt_coop")
	for i in 100:
		await settle(0.1)
		if main.multiplayer.get_peers().is_empty():
			break
	return ""


var divergences := 0
var compares := 0


## Both copies settle, swap digests, and every difference goes in the log.
func check(step_name: String, slack: float = 3.0) -> void:
	await settle(2.0)
	var mine := digest()
	var theirs: Variant = await sync(step_name + "_digest", mine)
	if theirs == null:
		return
	compares += 1
	var d := diff(mine, theirs, slack)
	divergences += d.size()
	say("[%s] %s (pieces %d, mined %d, stations %d, caches %d, creatures %d/%d, ships %d)" % [step_name, "copies agree" if d.is_empty() else "%d DIVERGENCES" % d.size(),
		(mine.pieces as Dictionary).size(), (mine.mined as Array).size(), (mine.stations as Array).size(), (mine.caches as Dictionary).size(),
		(mine.creatures as Dictionary).size(), (theirs.creatures as Dictionary).size(), (mine.ships as Dictionary).size()])
	var on_ground := 0
	for k: String in mine.caches:
		on_ground += things(mine.caches[k].items)
	say("    things: host's pack %d, guest's %d, on the ground %d, total %d; air host %.0f guest %.0f; hp host %.0f guest %.0f" % [things(mine.inv), things(theirs.inv), on_ground,
		things(mine.inv) + things(theirs.inv) + on_ground, mine.o2, theirs.o2, mine.hp, theirs.hp])
	for l in d:
		say("    " + l)


## Both mine the rock nearest the two of them, then one rock each beside it.
func mine_step() -> void:
	var mid := (p().global_position + (Net.others[guest].pos as Vector3)) * 0.5
	var rocks: Array = m().nodes.find_children("*", "StaticBody3D", false, false).filter(func(b: Node) -> bool: return b.get_meta("kind", "") == "rock")
	rocks.sort_custom(func(a: Node3D, b: Node3D) -> bool: return flat(a.global_position).distance_to(flat(mid)) < flat(b.global_position).distance_to(flat(mid)))
	var shared: Node3D = rocks[0]
	rocks.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(shared.global_position) < b.global_position.distance_to(shared.global_position))
	var plan := {"shared": shared.get_meta("node_id"), "host": rocks[1].get_meta("node_id"), "guest": rocks[2].get_meta("node_id")}
	say("mine: shared rock %s %.0f m from us, mine %s, the guest's %s (%.0f m and %.0f m from it)" % [plan.shared, flat(shared.global_position).distance_to(flat(mid)),
		plan.host, plan.guest, (rocks[1] as Node3D).global_position.distance_to(shared.global_position), (rocks[2] as Node3D).global_position.distance_to(shared.global_position)])
	await sync("mine_plan", plan)
	# Both at the rock before either swings, so both work on it together.
	var rock := node_body(plan.shared)
	if rock != null:
		await walk_to(rock.global_position, 2.2)
	await sync("at_rock")
	var before := p().inventory.duplicate()
	var r: Array = await mine(plan.shared)
	say("mine: shared rock, %d swings, broke it myself %s, got %s" % [r[0], r[1], inv_delta(before, p().inventory)])
	before = p().inventory.duplicate()
	r = await mine(plan.host)
	say("mine: my own rock, %d swings, broke it %s, got %s" % [r[0], r[1], inv_delta(before, p().inventory)])
	await sync("mine_done")
	await check("mine")


var fab_at := Vector3.ZERO
var room := Vector2i.ZERO


## The host sets down a fabricator; both build a 2x2 room beside it, a floor pair each, then the same wall
## at the same moment, then the rest of the walls split between them.
func room_step() -> void:
	p().inventory = Inventory.merge(p().inventory, {"fabricator_kit": 1, "stone": 60})
	var gen: TerrainGen = m().terrain_gen
	# Face away from the guest and set the fabricator down there.
	var away := (p().global_position - (Net.others[guest].pos as Vector3)) * Vector3(1, 0, 1)
	p().view_yaw = atan2(-away.normalized().x, -away.normalized().z) if away.length() > 0.1 else 0.0
	await tree.physics_frame
	m().call("_on_place", "fabricator_kit")
	await settle(0.5)
	var st: Station = m().stations.back()
	fab_at = st.global_position
	room = VoidBuild.cell_of(fab_at + Vector3(6, 0, 0))
	say("room: fabricator at %s, room cells from %s" % [arr(fab_at), room])
	await sync("room_plan", {"fab": arr(fab_at), "room": [room.x, room.y]})
	var stone := Inventory.count(p().inventory, "stone")
	for cell: Vector2i in [room, room + Vector2i(1, 0)]:
		var key := "cell:%d:%d" % [cell.x, cell.y]
		var mid := VoidBuild.cell_centre(cell)
		var point := Vector3(mid.x, gen.height(mid.x, mid.y), mid.y)
		say("room: floor %s: %s" % [key, await build("floor", key, point, point + Vector3(0, 0, -4))])
	await sync("floors_done")
	await settle(1.0)
	# The same wall at the same moment.
	var race := "h:%d:%d" % [room.x, room.y]
	var rp := Vector3(room.x * 2.0 + 1.0, 0, room.y * 2.0 + 0.25)
	rp.y = gen.height(rp.x, rp.z) + 0.15
	await walk_to(rp + Vector3(0, 0, -3.5), 0.8)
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
	for edge: Array in [["v", 0, 0], ["v", 0, 1], ["v", 2, 0], ["v", 2, 1]]:
		var key := "v:%d:%d" % [room.x + edge[1], room.y + edge[2]]
		var inside := -0.25 if edge[1] == 2 else 0.25
		var point := Vector3((room.x + edge[1]) * 2.0 + inside, 0, (room.y + edge[2]) * 2.0 + 1.0)
		point.y = gen.height(point.x, point.z) + 0.15
		say("room: wall %s: %s" % [key, await build("wall", key, point, point + Vector3(-3.5 if edge[1] == 0 else 3.5, 0, 0))])
	say("room: I spent %d stone" % (stone - Inventory.count(p().inventory, "stone")))
	await sync("room_done")
	await check("room")


var smelter_at := Vector3.ZERO


## A chest by the fabricator holds 10 of the host's stone; the guest crafts a smelter kit at the host's
## fabricator, drawing the stone it lacks from the chest, and sets the smelter down; the host smelts at it.
func craft_step() -> void:
	var gen: TerrainGen = m().terrain_gen
	var cell := VoidBuild.cell_of(fab_at + Vector3(0, 0, 3))
	var key := "fac:%d:%d" % [cell.x, cell.y]
	var mid := VoidBuild.cell_centre(cell)
	await walk_to(Vector3(mid.x, 0, mid.y), 2.5)
	m().do_op({"op": "place", "key": key, "kind": "chest", "y": gen.height(mid.x, mid.y) + 0.1, "extra": {"dir": 0}})
	p().inventory = Inventory.merge(p().inventory, {"stone": 10})
	m().do_op({"op": "store", "key": key, "items": {"stone": 10}})
	say("craft: chest %s holds %s" % [key, m().call("_machine_at", key).get("input")])
	await sync("chest", {"chest": key})
	var placed: Variant = await sync("smelter_placed")
	if placed == null or not (placed as Dictionary).has("at"):
		say("craft: the guest set no smelter down")
		await sync("craft_done")
		await check("craft")
		return
	smelter_at = v3(placed.at)
	await settle(1.0)
	var seen := m().stations.filter(func(s: Station) -> bool: return s.kind == "smelter")
	say("craft: guest's smelter here: %s" % [seen.map(func(s: Station) -> Array: return arr(s.global_position))])
	p().inventory = Inventory.merge(p().inventory, {"iron_ore": 4})
	await walk_to(smelter_at, 2.5)
	var before := p().inventory.duplicate()
	m().call("_on_craft", "iron_ingot")
	m().call("_on_craft", "iron_ingot")
	await settle(0.5)
	say("craft: smelting at the guest's smelter: %s (stations in reach %s)" % [inv_delta(before, p().inventory), m().stations_near(p().global_position)])
	await sync("craft_done")
	await check("craft")


## Three crawlers come at both; each fights what is at them with real swings. Creature places are sampled
## ten times a second on both sides and matched by clock afterwards.
func band_step() -> void:
	await sync("band_ready")
	var mid := (p().global_position + (Net.others[guest].pos as Vector3)) * 0.5
	var band: Array = m().spawn_band("crawler", mid + Vector3(6, 0, 0), 4)
	say("band: 4 crawlers at %s (cids %s)" % [arr(mid + Vector3(6, 0, 0)), band.map(func(c: Creature) -> int: return c.cid)])
	await sync("band_go")
	sample("band")
	await fight_band(band.size(), 60.0)
	sampling = false
	await sync("band_done")
	await settle(0.5)
	compare_samples("band", 3.0)
	await check("band")


## The guest dies and its pack falls; the host walks onto it. Then the host dies, and the guest walks onto
## the host's.
func death_step() -> void:
	# Stand off, so the guest's pack waits for me to walk to it.
	var g := Net.others[guest].pos as Vector3
	await walk_to(g + (p().global_position - g).normalized() * 8.0 + Vector3(0.1, 0, 0), 1.0)
	await sync("host_away")
	await sync("guest_dead")
	await settle(1.0)
	var theirs := m().caches.filter(func(c: Cache) -> bool: return is_instance_valid(c) and c.owner_key == Net.key_of(guest))
	say("death: the guest's packs here: %s" % [theirs.map(func(c: Cache) -> Array: return [c.pid, c.items, arr(c.global_position)])])
	if not theirs.is_empty():
		var pack: Cache = theirs[0]
		var before := p().inventory.duplicate()
		var items := pack.items.duplicate()
		var pid := pack.pid
		await walk_to(pack.global_position, 0.8)
		await settle(1.5)
		say("death: walked onto the guest's pack %s: got %s; pack gone here %s" % [items, inv_delta(before, p().inventory), m().call("_pack", pid) == null])
	await sync("guest_pack_taken")
	await check("guest_death")
	# Now I fall.
	p().inventory = Inventory.merge(p().inventory, {"copper_ore": 3})
	var held := p().inventory.duplicate()
	await sync("guest_away")
	p().receive_hit(10000.0, p().global_position + Vector3(1, 0, 0), "crawler")
	await settle(1.0)
	var mine := m().caches.filter(func(c: Cache) -> bool: return is_instance_valid(c) and c.owner_key == Net.my_key())
	say("death: I fell holding %s; kept %s; my pack %s" % [held, p().inventory, mine.map(func(c: Cache) -> Array: return [c.pid, c.items])])
	await settle(3.0)
	await sync("host_dead", {"pid": mine[0].pid if not mine.is_empty() else 0})
	await sync("host_pack_taken")
	await check("host_death")


## The host builds a ship (cockpit over a thruster); the guest boards it, climbs and lands.
func ship_step() -> void:
	var gen: TerrainGen = m().terrain_gen
	var me := p().global_position
	var at := Vector3(me.x + 6, gen.height(me.x + 6, me.z) + 4.0, me.z)
	m().do_op({"op": "ship_place", "sid": 0, "cell": [0, 0, 0], "kind": "cockpit", "dir": 0, "at": at, "yaw": 0.0})
	var sb: ShipBody = m().ships.back()
	m().do_op({"op": "ship_place", "sid": sb.sid, "cell": [0, -1, 0], "kind": "ion_thruster", "dir": 3})
	say("ship: built ship %d at %s, blocks %d" % [sb.sid, arr(at), sb.ship.blocks.size()])
	await sync("ship_built", {"sid": sb.sid, "at": arr(at)})
	sample("ship")
	await sync("ship_flown")
	sampling = false
	await settle(0.5)
	compare_samples("ship", 5.0)
	say("ship: now at %s, pilot %d" % [arr(sb.global_position), sb.pilot_peer])
	await check("ship")


## The host saves; what is in the file must be what is in its world. The guest leaves and rejoins.
func save_step() -> void:
	# A check never writes the save file (Capture.active), so the save is the snapshot write_save would write.
	var r := SaveData.parse(m().snapshot())
	var mine := digest()
	if r.data == null:
		say("save: the save can't be read back: %s" % r.error)
	else:
		var s: SaveData = r.data
		var lost := PackedStringArray()
		for k: String in mine.pieces:
			if not s.pieces.has(k):
				lost.append("piece " + k)
		for id: String in mine.mined:
			if not s.mined.has(id):
				lost.append("mined " + id)
		if s.stations.size() != (mine.stations as Array).size():
			lost.append("stations %d of %d" % [s.stations.size(), (mine.stations as Array).size()])
		if s.ships.size() != (mine.ships as Dictionary).size():
			lost.append("ships %d of %d" % [s.ships.size(), (mine.ships as Dictionary).size()])
		if s.caches.size() != (mine.caches as Dictionary).size():
			lost.append("caches %d of %d" % [s.caches.size(), (mine.caches as Dictionary).size()])
		var chest_held := {}
		for k: String in s.factory_items:
			chest_held[k] = s.factory_items[k].input
		say("save: %s; chests in it %s" % ["it holds everything in the world" if lost.is_empty() else "MISSING " + ", ".join(lost), chest_held])
	await sync("saved")
	await sync("left")
	await settle(2.0)
	say("save: with the guest gone, others %s, keys %s" % [Net.others.keys(), Net.keys])
	for i in 1200:
		await settle(0.05)
		if not Net.others.is_empty() and (m().get("_puppets") as Dictionary).size() == 1:
			break
	if Net.others.is_empty():
		say("save: the guest never came back")
		return
	guest = Net.others.keys()[0]
	say("save: the guest is back as peer %d, key %d" % [guest, Net.key_of(guest)])
	await sync("rejoined")
	await check("rejoin")
	await settle(5.0)
	say("save: 5 s on, the host's word on the guest's pack: %s" % [Net.packs.get(guest, "none")])


## Fight what is at me until `count` crawlers are dead (on this copy) or `limit` s pass, sampling.
func fight_band(count: int, limit: float) -> void:
	var start := now()
	var hp := p().vitals.health
	var swings := 0
	while now() - start < limit:
		var living := creatures()
		if living.is_empty():
			break
		var target: Creature = null
		for c: Creature in m().creatures:
			if is_instance_valid(c) and c.state != Creature.State.DEAD and (target == null or c.global_position.distance_to(p().global_position) < target.global_position.distance_to(p().global_position)):
				target = c
		if target == null:
			break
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
	say("band: %.0f s, %d swings, hp %.0f -> %.0f (last hurt by '%s'), %d of %d still alive here, dead %s" % [now() - start, swings, hp, p().vitals.health, p().hurt_by, creatures().size(), count, p().dead])


## Match the guest's samples of `what` to mine by clock and say how far apart the copies were.
func compare_samples(what: String, slack: float) -> void:
	var mine := _samples("%s/host_%s_samples.txt" % [DIR, what])
	var theirs := _samples("%s/guest_%s_samples.txt" % [DIR, what])
	if mine.is_empty() or theirs.is_empty():
		say("%s samples: host %d, guest %d" % [what, mine.size(), theirs.size()])
		return
	var worst := 0.0
	var total := 0.0
	var n := 0
	var over := 0
	var missing := 0
	for g: Dictionary in theirs:
		var best: Dictionary = mine[0]
		for h: Dictionary in mine:
			if absf(float(h.t) - float(g.t)) < absf(float(best.t) - float(g.t)):
				best = h
		if absf(float(best.t) - float(g.t)) > 0.06:
			continue
		for k: String in best.c:
			if not (g.c as Dictionary).has(k):
				missing += 1
				continue
			var dist := v3(best.c[k].slice(1)).distance_to(v3(g.c[k].slice(1)))
			worst = maxf(worst, dist)
			total += dist
			n += 1
			if dist > slack:
				over += 1
	say("%s samples: %d matched pairs, apart on average %.2f m, worst %.2f m, %d over %.0f m, %d seen on the host only" % [what, n, total / maxf(n, 1), worst, over, slack, missing])
	if over > 0:
		divergences += 1


func _samples(path: String) -> Array:
	var list := []
	if not FileAccess.file_exists(path):
		return list
	for line in FileAccess.get_file_as_string(path).split("\n", false):
		var v: Variant = JSON.parse_string(line)
		if v is Dictionary:
			list.append(v)
	return list
