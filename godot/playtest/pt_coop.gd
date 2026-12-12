## Run (not part of verify), from godot/, on a port of its own (never 24560, which verify's co-op uses):
##   rm -rf /tmp/outhold-playtest/pt16 && mkdir -p /tmp/outhold-playtest/pt16
##   godot --headless --path . -- --check=../playtest/pt_coop_host --host --port=24600 --key=1616 \
##     --save-file=/tmp/outhold-playtest/pt16/host.save > /tmp/outhold-playtest/pt16/host.log 2>&1 &
##   sleep 4; godot --headless --path . -- --check=../playtest/pt_coop_guest --join=127.0.0.1 --port=24600 \
##     --save-file=/tmp/outhold-playtest/pt16/guest.save > /tmp/outhold-playtest/pt16/guest.log 2>&1; wait
## Playtest round PT16: two players, a host and a guest as two headless instances, play together for
## several game minutes with the real controls where there are any: both mine the same rock and one each
## beside it, both build one room (floors, walls, and the same wall at the same moment), the guest crafts at
## the host's fabricator drawing from the host's chest and the host smelts at the guest's smelter, a band of
## crawlers comes at both, each dies and the other walks onto their pack, the guest flies the host's ship,
## the host saves (the snapshot write_save would write: a check never writes the file) and the guest leaves
## and rejoins. After each step both write a digest of their copy of the
## world (pieces, mined nodes, stations, machine contents, packs on the ground, creatures, ships, their own
## pack and the host's word on the guest's) to /tmp/outhold-playtest/pt16/, and the host lists every
## divergence. The two sides keep in step by files there (sync). Report: /tmp/outhold-playtest/pt_coop.txt.
## This file holds what both sides share; pt_coop_host.gd and pt_coop_guest.gd play the sides.
extends RefCounted

const DIR := "/tmp/outhold-playtest/pt16"
## Real seconds a side waits for the other at a sync before giving up.
const PATIENCE := 150.0

var side := ""
var other := ""
var tree: SceneTree
var out := PackedStringArray()
var t0 := 0.0
var stuck := 0


func m() -> Main:
	return tree.current_scene as Main


func p() -> VoidPlayer:
	return m().player


func now() -> float:
	return Time.get_ticks_msec() / 1000.0 - t0


func say(line: String) -> void:
	var s := "%6.1f  %s" % [now(), line]
	out.append(s)
	print("pt16 %s %s" % [side, s])


## Write this side's mark for `step_name` (with `data`), then wait for the other side's and return its data
## (null if it never came).
func sync(step_name: String, data: Dictionary = {}) -> Variant:
	var f := FileAccess.open("%s/%s_%s.json" % [DIR, side, step_name], FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	var path := "%s/%s_%s.json" % [DIR, other, step_name]
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < PATIENCE * 1000.0:
		if FileAccess.file_exists(path):
			var text := FileAccess.get_file_as_string(path)
			if text != "":
				return JSON.parse_string(text)
		await tree.process_frame
	say("SYNC TIMEOUT at %s: the %s never got there" % [step_name, other])
	return null


func wait_awake() -> void:
	for i in 3000:
		await tree.process_frame
		if m() != null and m().player.process_mode != Node.PROCESS_MODE_DISABLED and m().player.is_inside_tree():
			return


func settle(seconds: float) -> void:
	await tree.create_timer(seconds).timeout


func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func v3(a: Variant) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]


func release() -> void:
	for a: String in ["move_forward", "sprint", "jump"]:
		Input.action_release(a)


## Walk with the real controls to within `near` m of `to` (flat), sprinting, jumping when stuck. Gives up
## after `give_up` real seconds and is set down there instead (a bot artefact, counted and logged).
func walk_to(to: Vector3, near: float, give_up: float = 25.0) -> float:
	var walked := 0.0
	var last := p().global_position
	var still := 0.0
	var start := now()
	while flat(p().global_position).distance_to(flat(to)) > near and now() - start < give_up and not p().dead:
		var d := to - p().global_position
		p().view_yaw = atan2(-d.x, -d.z)
		Input.action_press("move_forward")
		if p().vitals.stamina > 20.0:
			Input.action_press("sprint")
		elif p().vitals.stamina < 2.0:
			Input.action_release("sprint")
		await tree.physics_frame
		var step := flat(p().global_position).distance_to(flat(last))
		walked += step
		last = p().global_position
		still = still + 1.0 / Engine.physics_ticks_per_second if step < 0.01 else 0.0
		if still > 0.6:
			still = 0.0
			Input.action_press("jump")
			await tree.physics_frame
			Input.action_release("jump")
	release()
	if flat(p().global_position).distance_to(flat(to)) > near and not p().dead:
		stuck += 1
		say("  (bot) stuck walking to %s from %s; set down there" % [arr(to), arr(p().global_position)])
		var gen: TerrainGen = m().terrain_gen
		var at := to + (p().global_position - to).normalized() * (near * 0.8)
		p().global_position = Vector3(at.x, gen.height(at.x, at.z) + 0.3, at.z)
		p().velocity = Vector3.ZERO
	for i in 6:
		await tree.physics_frame
	return walked


## Point the camera at `point` (the third-person camera moves as it turns, so a few passes), then nudge
## the aim until the build ray lands on the point (the ground there may not be where the terrain says).
func aim_at(point: Vector3) -> void:
	var target := point
	for i in 10:
		var cam := p().camera
		var d := (target - cam.global_position).normalized()
		p().view_yaw = atan2(-d.x, -d.z)
		p().view_pitch = asin(clampf(d.y, -1.0, 1.0))
		await tree.process_frame
		await tree.physics_frame
		if i < 3:
			continue
		var hit: Variant = m().call("_aim_point")
		if hit == null:
			continue
		var err := flat(point) - flat((hit as Dictionary).position)
		if err.length() < 0.05:
			return
		target += Vector3(err.x, 0, err.y)


func node_body(id: String) -> StaticBody3D:
	for body: Node in m().nodes.find_children("*", "StaticBody3D", false, false):
		if is_instance_valid(body) and not body.is_queued_for_deletion() and body.get_meta("node_id", "") == id:
			return body as StaticBody3D
	return null


## Swing the real drill at node `id` until it is gone here (broken by us or by the other player). Returns
## [swings, broke it ourselves].
func mine(id: String) -> Array:
	var swings := 0
	var body := node_body(id)
	if body == null:
		return [0, false]
	var at := body.global_position
	await walk_to(at, 2.2)
	var mined_before := 0
	while swings < 60 and not p().dead:
		body = node_body(id)
		if body == null:
			break
		await aim_at(body.global_position + Vector3(0, 0.5, 0))
		mined_before = int(m().save.stats.get("mined", 0))
		p().call("_try_swing")
		swings += 1
		for i in 40:
			await tree.physics_frame
			if node_body(id) == null:
				break
			if float(p().get("_swing_cooldown")) <= 0.0 and i > 12:
				break
		if p().vitals.stamina < 10.0:
			while p().vitals.stamina < 60.0:
				await tree.physics_frame
	return [swings, int(m().save.stats.get("mined", 0)) > mined_before]


## Aim at `point` as a builder would and place `kind` there with the real place_aimed. Returns what
## happened: "placed", "refused here: …" or "aimed at <other key>".
func build(kind: String, key: String, point: Vector3, stand: Vector3) -> String:
	await walk_to(stand, 0.8, 15.0)
	m().set("_build_kind", kind)
	m().set("_build_dir", 0)
	await aim_at(point)
	var aimed: String = m().call("_aimed_key")
	if aimed != key:
		return "aimed at '%s', not %s" % [aimed, key]
	return "placed" if m().call("place_aimed") else "refused here"


## Everything shared in this copy of the world, plus this player's pack, as plain JSON values.
func digest() -> Dictionary:
	var w := m()
	var pieces := {}
	for k: String in w.base.pieces:
		pieces[k] = "%s@%.2f" % [w.base.pieces[k].kind, float(w.base.pieces[k].get("y", 0.0))]
	var mined: Array = w.nodes.mined.keys()
	mined.sort()
	var stations := []
	for st: Station in w.stations:
		stations.append("%s@%.1f,%.1f" % [st.kind, st.global_position.x, st.global_position.z])
	stations.sort()
	var caches := {}
	for c: Cache in w.caches:
		if is_instance_valid(c):
			caches[str(c.pid)] = {"owner": c.owner_key, "items": c.items, "at": [snappedf(c.global_position.x, 0.1), snappedf(c.global_position.z, 0.1)]}
	var ships := {}
	for sb: ShipBody in w.ships:
		if not is_instance_valid(sb):
			continue
		var blocks := []
		for cell: Vector3i in sb.ship.blocks:
			blocks.append("%d,%d,%d:%s" % [cell.x, cell.y, cell.z, sb.ship.blocks[cell].kind])
		blocks.sort()
		ships[str(sb.sid)] = {"blocks": blocks, "at": arr(sb.global_position), "pilot": sb.pilot_peer, "hold": sb.hold, "builder": sb.builder}
	return JSON.parse_string(JSON.stringify({"side": side, "peer": w.multiplayer.get_unique_id(), "key": Net.my_key(), "pieces": pieces,
		"mined": mined, "stations": stations, "machines": w.call("_factory_contents"), "caches": caches, "creatures": creatures(),
		"ships": ships, "inv": p().inventory, "packs": Net.packs, "milestone": w.save.milestone, "credits": w.save.credits,
		"at": arr(p().global_position), "hp": p().vitals.health, "o2": p().vitals.oxygen}))


var sampling := false


## Ten times a second until `sampling` goes false: the creatures and ships this copy draws, with the
## wall clock, to DIR/<side>_<what>_samples.txt (matched by clock afterwards by the host).
func sample(what: String) -> void:
	sampling = true
	var f := FileAccess.open("%s/%s_%s_samples.txt" % [DIR, side, what], FileAccess.WRITE)
	while sampling:
		var c := creatures()
		for sb: ShipBody in m().ships:
			if is_instance_valid(sb):
				c["ship%d" % sb.sid] = ["ship", snappedf(sb.global_position.x, 0.01), snappedf(sb.global_position.z, 0.01), snappedf(sb.global_position.y, 0.01)]
		f.store_line(JSON.stringify({"t": Time.get_unix_time_from_system(), "c": c}))
		await settle(0.1)
	f.close()


## The living creatures this copy draws: cid -> [kind, x, z, y].
func creatures() -> Dictionary:
	var w := m()
	var list := {}
	var all: Array = w.remote_creatures.values() if Net.is_guest() else w.creatures
	for c: Creature in all:
		if is_instance_valid(c) and c.state != Creature.State.DEAD:
			list[str(c.cid)] = [c.kind, snappedf(c.global_position.x, 0.01), snappedf(c.global_position.z, 0.01), snappedf(c.global_position.y, 0.01)]
	return list


## Every difference between two copies' digests (host `a`, guest `b`), one line each; creature places
## within `slack` m count as the same.
func diff(a: Dictionary, b: Dictionary, slack: float = 3.0) -> PackedStringArray:
	var lines := PackedStringArray()
	for section: String in ["pieces", "machines", "caches", "ships"]:
		var da: Dictionary = a[section]
		var db: Dictionary = b[section]
		for k: String in da:
			if not db.has(k):
				lines.append("%s %s only on the host: %s" % [section, k, da[k]])
			elif section == "caches" and (da[k].owner != db[k].owner or da[k].items != db[k].items or Vector2(da[k].at[0], da[k].at[1]).distance_to(Vector2(db[k].at[0], db[k].at[1])) > 0.5):
				lines.append("cache %s: host %s, guest %s" % [k, da[k], db[k]])
			elif section == "ships" and (da[k].blocks != db[k].blocks or da[k].pilot != db[k].pilot or da[k].hold != db[k].hold or v3(da[k].at).distance_to(v3(db[k].at)) > 2.0):
				lines.append("ship %s: host %s, guest %s" % [k, da[k], db[k]])
			elif section in ["pieces", "machines"] and da[k] != db[k]:
				lines.append("%s %s: host %s, guest %s" % [section, k, da[k], db[k]])
		for k: String in db:
			if not da.has(k):
				lines.append("%s %s only on the guest: %s" % [section, k, db[k]])
	for section: String in ["mined", "stations"]:
		var only_a: Array = (a[section] as Array).filter(func(x: Variant) -> bool: return not (b[section] as Array).has(x))
		var only_b: Array = (b[section] as Array).filter(func(x: Variant) -> bool: return not (a[section] as Array).has(x))
		if not only_a.is_empty():
			lines.append("%s only on the host: %s" % [section, only_a])
		if not only_b.is_empty():
			lines.append("%s only on the guest: %s" % [section, only_b])
	var ca: Dictionary = a.creatures
	var cb: Dictionary = b.creatures
	for k: String in ca:
		if not cb.has(k):
			lines.append("creature %s (%s) alive on the host, not on the guest" % [k, ca[k][0]])
		elif Vector2(ca[k][1], ca[k][2]).distance_to(Vector2(cb[k][1], cb[k][2])) > slack:
			lines.append("creature %s (%s) %.1f m apart" % [k, ca[k][0], Vector2(ca[k][1], ca[k][2]).distance_to(Vector2(cb[k][1], cb[k][2]))])
	for k: String in cb:
		if not ca.has(k):
			lines.append("creature %s (%s) alive on the guest, not on the host" % [k, cb[k][0]])
	if a.milestone != b.milestone or a.credits != b.credits:
		lines.append("progress: host milestone %s credits %s, guest %s %s" % [a.milestone, a.credits, b.milestone, b.credits])
	var told: Variant = (a.packs as Dictionary).get(str(int(b.peer)))
	if told == null:
		lines.append("the host has no word of the guest's pack")
	elif told != b.inv:
		lines.append("the guest's pack: it holds %s, the host thinks %s" % [b.inv, told])
	return lines


## How many things (not gear) are in `items`.
func things(items: Dictionary) -> int:
	var n := 0
	for k: String in items:
		if not Gear.is_gear(k):
			n += int(items[k])
	return n


func inv_delta(before: Dictionary, after: Dictionary) -> Dictionary:
	var d := {}
	for k: String in after:
		if int(after[k]) != int(before.get(k, 0)):
			d[k] = int(after[k]) - int(before.get(k, 0))
	for k: String in before:
		if not after.has(k):
			d[k] = -int(before[k])
	return d


func write(name: String) -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/outhold-playtest")
	var f := FileAccess.open("/tmp/outhold-playtest/%s.txt" % name, FileAccess.WRITE)
	f.store_string("\n".join(out) + "\n")
	f.close()
