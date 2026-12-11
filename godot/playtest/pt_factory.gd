## Run (not part of verify): godot --headless --path godot -- --check=../playtest/pt_factory
## Playtest round: the first factory, built as a player following the goals would. From the goal
## "factory" on, beside the iron deposit nearest the pod: a fabricator kit set down, then the real
## place_aimed (camera aimed at each cell) puts down a miner, two belts and a smelter, exactly what the goal
## names; then two solar panels for the goal "power" (a battery is tried too, before and after its
## milestone). That first line runs three game minutes as the goal text has it (no chest after the
## smelter) and E on the smelter is tried; then a belt and a chest go on and it runs a whole day and night
## at 8x, and again with four panels and three batteries. Every ten game seconds it samples daylight,
## supply, demand, the battery, the share met, ingots in the chest and on belts, the miner's and smelter's
## buffers and any panel worn offline (logged every 30); per game minute it compares ingots made with
## Factory's promise (one miner: 30 ore, 15 ingots a minute). The goal panel's text as it moves on, every
## refusal and the totals go to /tmp/outhold-playtest/factory.txt.
extends RefCounted

const SPEED := 8.0
## Panels the bot builds: what the goal "power" asks for at noon (14 kW of miner and smelter, 8 kW a panel).
const PANELS := 2

var out := PackedStringArray()
var main: Node
var tree: SceneTree
var p: VoidPlayer
var gen: TerrainGen
var base: Base
var factory: Factory
var sky: SkyCycle
var goal_seen := ""


func run(m: Node) -> String:
	main = m
	tree = m.get_tree()
	DirAccess.make_dir_recursive_absolute("/tmp/outhold-playtest")
	for i in 1200:
		await tree.process_frame
		p = main.get("player")
		if p != null and p.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	gen = main.get("terrain_gen")
	base = main.get("base")
	factory = main.get("factory")
	sky = main.get("sky")
	var save: SaveData = main.get("save")
	# A player who has done the first five goals: on "factory", with what the pieces cost in the pack.
	save.goal = Goals.index("factory")
	p.inventory = {"hand_drill": 1, "fabricator_kit": 1, "iron_ingot": 80, "plate": 60, "circuit": 4, "stone": 60, "wire": 60, "glass": 40, "copper_ingot": 20, "sulphur": 20}
	await tree.create_timer(1.2).timeout
	_goal()
	# The iron deposit nearest the pod, and a cell beside it whose nearest deposit is that iron.
	var pod: Node3D = main.get("pod")
	var iron := Vector2.INF
	var others: Array[Vector2] = []
	for cx in range(-6, 6):
		for cz in range(-6, 6):
			for n: Dictionary in Nodes.in_cell(gen, cx, cz):
				var at := Vector2(n.x, n.z)
				if n.kind == "iron" and (iron == Vector2.INF or at.distance_to(_flat(pod.global_position)) < iron.distance_to(_flat(pod.global_position))):
					iron = at
				others.append(at)
	if iron == Vector2.INF:
		return "no iron deposit near the pod"
	out.append("iron deposit %.0f m from the pod at (%.0f, %.0f)" % [iron.distance_to(_flat(pod.global_position)), iron.x, iron.y])
	# The line runs east from a miner cell 3 m west of the deposit's centre (inside reach).
	var mc := VoidBuild.cell_of(Vector3(iron.x - 3.0, 0, iron.y + 3.0))
	out.append("miner cell %s, ore there by _ore_near: %s" % [mc, main.call("_ore_near", VoidBuild.cell_centre(mc))])
	# Stand near and set the fabricator down, facing away from the line.
	_stand(mc + Vector2i(2, 4))
	p.view_yaw = 0.0
	main.call("_on_place", "fabricator_kit")
	await _settle()
	main.set("build_mode", true)
	# The goal "factory": miner, belt, belt, smelter, facing east (dir 1).
	var line := ["miner", "belt", "belt", "smelter_m"]
	for i in line.size():
		await _place(line[i], mc + Vector2i(i, 0), 1)
	await tree.create_timer(1.2).timeout
	_goal()
	var sm := mc + Vector2i(3, 0)
	var miner: Dictionary = factory.machine_at(mc)
	var smelter: Dictionary = factory.machine_at(sm)
	out.append("miner digs %s; smelter makes %s" % [miner.get("ore", "?"), smelter.get("recipe", "?")])
	# The goal "power": solar panels two rows north; the battery, which the goal names too.
	for i in PANELS:
		await _place("solar_panel", mc + Vector2i(i, -3), 0, Vector2i(0, -3))
	await _place("battery", mc + Vector2i(PANELS + 1, -3), 0, Vector2i(0, -3))
	await tree.create_timer(1.2).timeout
	_goal()
	# Three game minutes from dawn as the goal text builds it: nothing takes the smelter's ingots away.
	sky.time = floorf(sky.time / SkyCycle.DAY_SECONDS) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 0.3
	Engine.time_scale = SPEED
	var t0 := sky.time
	while sky.time - t0 < 180.0:
		_keep_alive()
		await tree.process_frame
	Engine.time_scale = 1.0
	out.append("after 180 s with no chest: smelter out %s in %s, belts hold %d, miner out %s, made %s" % [smelter.output, smelter.input, _on_belts(), miner.output, _made()])
	# What E on the smelter offers a player who wants those ingots.
	var pick: ChoicePanel = main.get("choices")
	var before := Inventory.count(p.inventory, "iron_ingot")
	main.call("_use_factory", "fac:%d:%d" % [sm.x, sm.y])
	var offered := _panel_text(pick)
	if offered.contains("Take what it made"):
		pick.picked.emit("chest:take")
	pick.close()
	out.append("E on the smelter: %s; ingots in pack %d -> %d, smelter out now %s" % [offered, before, Inventory.count(p.inventory, "iron_ingot"), smelter.output])
	# A player who notices: a belt on from the smelter into a chest; then a battery once milestone 1 is in.
	await _place("belt", sm + Vector2i(1, 0), 1)
	await _place("chest", sm + Vector2i(2, 0), 1)
	if base.count_of({"battery": 0}).is_empty():
		save.milestone = maxi(save.milestone, Milestones.tier_of("battery"))
		out.append("milestone %d (%s) handed in for the battery" % [save.milestone, Milestones.TIERS[save.milestone - 1].name])
		await _place("battery", mc + Vector2i(PANELS + 1, -3), 0, Vector2i(0, -3))
	var chest: Dictionary = factory.machine_at(sm + Vector2i(2, 0))
	_stand(mc + Vector2i(2, 4))
	await _day("goal build: %d panels, 1 battery" % PANELS, miner, smelter, chest)
	# What it takes to run all night: panels and batteries for a day's 14 kW (see the report's sums).
	for i in range(PANELS, 4):
		await _place("solar_panel", mc + Vector2i(i - 4, -3), 0, Vector2i(0, -3))
	for i in 2:
		await _place("battery", mc + Vector2i(PANELS + 2 + i, -3), 0, Vector2i(0, -3))
	_stand(mc + Vector2i(2, 4))
	await _day("4 panels, 3 batteries", miner, smelter, chest)
	_goal()
	print("factory ", "\n factory ".join(out))
	var f := FileAccess.open("/tmp/outhold-playtest/factory.txt", FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	return ""


## A full day and night from dawn at SPEED, the battery empty at the start, sampled every 10 game seconds.
func _day(label: String, miner: Dictionary, smelter: Dictionary, chest: Dictionary) -> void:
	var save: SaveData = main.get("save")
	out.append("-- a day and night, %s" % label)
	sky.time = floorf(sky.time / SkyCycle.DAY_SECONDS) * SkyCycle.DAY_SECONDS + SkyCycle.DAY_SECONDS * 1.25
	main.set("battery_charge", 0.0)
	# The chest emptied by hand first (it holds Factory.STORE_CAP.chest; full, the line stops).
	chest.input = {}
	var full_at := -1.0
	_seen = {}
	Engine.time_scale = SPEED
	var t0 := sky.time
	var next := 0.0
	var minute_ingots := 0
	var last_made := 0
	var per_min := PackedStringArray()
	var day_ingots := 0
	var night_ingots := 0
	var day_s := 0.0
	var night_s := 0.0
	var short_s := 0.0
	var dead_s := 0.0
	var worn := 0
	var top_charge := 0.0
	var last_t := sky.time
	var counted := {}
	while sky.time - t0 < SkyCycle.DAY_SECONDS:
		_keep_alive()
		await tree.process_frame
		var dt := sky.time - last_t
		last_t = sky.time
		var share := float(main.get("power_share"))
		var lit := sky.daylight()
		if lit > 0.0:
			day_s += dt
		else:
			night_s += dt
		if share < 0.999:
			short_s += dt
		if share <= 0.001:
			dead_s += dt
		top_charge = maxf(top_charge, float(main.get("battery_charge")))
		if full_at < 0.0 and Factory._held(chest.input) >= int(Factory.STORE_CAP.chest):
			full_at = sky.time - t0
		_tally(counted)
		var e := sky.time - t0
		if e >= next:
			next += 10.0
			var made := int(counted.get("iron_ingot", 0))
			if lit > 0.0:
				day_ingots += made - last_made
			else:
				night_ingots += made - last_made
			minute_ingots += made - last_made
			last_made = made
			var offline := 0
			for k: String in base.pieces:
				if base.is_offline(k):
					offline += 1
			worn = maxi(worn, offline)
			if int(e) % 30 == 0:
				out.append("%5.0f s  %-5s light %.2f storm %.2f  supply %5.1f kW demand %5.1f  battery %6.0f / %6.0f kJ  share %.2f  ore %3d ingots %3d  chest %3d  belts %d  miner out %d  smelter in %d out %d%s" % [
					e, "day" if lit > 0.0 else "night", lit, VoidWeather.storm(save.world_seed, sky.time, main.get("planet")), main.get("_supplied"), main.get("_demanded"),
					main.get("battery_charge"), main.get("_battery_capacity"), share, int(counted.get("iron_ore", 0)), made, Inventory.count(chest.input, "iron_ingot"), _on_belts(),
					Inventory.count(miner.output, "iron_ore"), Inventory.count(smelter.input, "iron_ore"), Inventory.count(smelter.output, "iron_ingot"),
					"  OFFLINE %d" % offline if offline > 0 else ""])
			if int(e) % 60 == 0 and e > 0.0:
				per_min.append("%d" % minute_ingots)
				minute_ingots = 0
	Engine.time_scale = 1.0
	var total := int(counted.get("iron_ingot", 0))
	out.append("ingots per game minute: %s" % ", ".join(per_min))
	out.append("lit: %.0f s, %d ingots (%.1f/min); dark: %.0f s, %d ingots (%.1f/min); promised %.1f/min at full power" % [
		day_s, day_ingots, day_ingots / maxf(day_s, 1.0) * 60.0, night_s, night_ingots, night_ingots / maxf(night_s, 1.0) * 60.0, 60.0 / float(Factory.MACHINES.miner.seconds) / 2.0])
	out.append("whole day: %d ingots (%.1f/min), %d ore dug; battery peaked at %.0f kJ; short of power %.0f s, none at all %.0f s; most pieces offline at once %d" % [
		total, total / SkyCycle.DAY_SECONDS * 60.0, int(counted.get("iron_ore", 0)), top_charge, short_s, dead_s, worn])
	out.append("chest holds %s%s" % [chest.input, ", full (line stopped) at %.0f s" % full_at if full_at >= 0.0 else ""])


## Counts what the factory made since the last look (it's emptied by the production panel's slices every
## ten seconds, so it is read every frame).
func _tally(into: Dictionary) -> void:
	for id: String in factory.produced:
		var n := int(factory.produced[id])
		var seen := int(_seen.get(id, 0))
		if n >= seen:
			into[id] = int(into.get(id, 0)) + n - seen
		else:
			into[id] = int(into.get(id, 0)) + n
		_seen[id] = n
	for id: String in _seen.keys():
		if not factory.produced.has(id):
			_seen.erase(id)


var _seen := {}


func _made() -> Dictionary:
	return main.call("per_minute")


func _on_belts() -> int:
	var n := 0
	for cell: Vector2i in factory.belts:
		n += (factory.belts[cell].items as Array).size()
	return n


## The goal panel's text, logged when it changes.
func _goal() -> void:
	var hud: Node = main.get("hud")
	var g: String = hud.get("_raw_goal")
	if g != goal_seen:
		goal_seen = g
		out.append("goal panel: %s (save.goal %d)" % [g.replace("\n", " | "), (main.get("save") as SaveData).goal])


func _panel_text(panel: ChoicePanel) -> String:
	var parts := PackedStringArray()
	for l: Label in panel.find_children("*", "Label", true, false):
		if l.visible and l.text != "":
			parts.append(l.text)
	for b: Button in panel.find_children("*", "Button", true, false):
		if b.visible and b.text != "":
			parts.append("[%s]" % b.text)
	return " ".join(parts)


## The pilot is not what's tested: air, warmth and health stay full (a bot standing still all night).
func _keep_alive() -> void:
	p.vitals.oxygen = 100.0
	p.vitals.health = maxf(p.vitals.health, 100.0)
	p.vitals.heat = 100.0


func _stand(cell: Vector2i) -> void:
	var c := VoidBuild.cell_centre(cell)
	p.global_position = Vector3(c.x, gen.height(c.x, c.y) + 0.4, c.y)
	p.velocity = Vector3.ZERO


func _settle() -> void:
	for i in 12:
		await tree.physics_frame


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Place `kind` facing `dir` at `cell` the way a player does: stand three cells off (`from`), aim the camera at
## the cell's middle, place_aimed. Logs a refusal (the HUD's words) or a piece landing elsewhere.
func _place(kind: String, cell: Vector2i, dir: int, from := Vector2i(0, 3)) -> void:
	main.set("_build_kind", kind)
	main.set("_build_dir", dir)
	_stand(cell + from)
	await _settle()
	var c := VoidBuild.cell_centre(cell)
	var target := Vector3(c.x, gen.height(c.x, c.y), c.y)
	var want := "fac:%d:%d" % [cell.x, cell.y]
	var aimed := ""
	# Aim at the cell's middle; where the ray meets a rise first, shift the aim point the other way (as a
	# player nudges the mouse until the ghost sits on the right cell).
	for i in 8:
		var cam: Camera3D = p.get("camera")
		var d := (target - cam.global_position).normalized()
		p.view_yaw = atan2(-d.x, -d.z)
		p.view_pitch = asin(clampf(d.y, -1.0, 1.0))
		await _settle()
		aimed = main.call("_aimed_key")
		if aimed == want or aimed == "":
			break
		var off := VoidBuild.cell_centre(VoidBuild._cell_from(aimed)) - c
		target -= Vector3(off.x, 0, off.y) * 0.4
	var hud: Node = main.get("hud")
	(hud.get("_message") as Label).text = ""
	var ok: bool = main.call("place_aimed")
	var said: String = (hud.get("_message") as Label).text
	if not ok:
		out.append("place %s at %s: refused (%s), aimed %s" % [kind, want, said, aimed])
	elif not base.pieces.has(want):
		out.append("place %s: wanted %s, landed at %s" % [kind, want, aimed])
	else:
		out.append("placed %s at %s%s" % [kind, want, " (%s)" % said if said != "" else ""])
