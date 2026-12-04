## Simulated gameplay rounds: a bot plays the real game for several rounds (Rounds.STEPS: mines the nearest
## boulders, crafts and places a fabricator then floors, eats, walks out past the pod's air and back,
## fights a crawler, saves and reads the save back) and after every step the pilot and world must still
## make sense (Rounds.problems). Every round is logged ("round 2 trek: …") so a failure says where.
## Rounds: --rounds=N (default Rounds.DEFAULT_ROUNDS); the trek direction comes from --rounds-seed=N.
extends RefCounted

var main: Node
var tree: SceneTree
var player: VoidPlayer
var gen: TerrainGen
var rng := RandomNumberGenerator.new()
var round_no := 0
var deaths := 0
## Deaths the bot went looking for (the "lost" step walks out until the air runs out).
var meant_deaths := 0
var issues: Array[String] = []
## Where the bot builds: by the fabricator it placed in the first round.
var _yard := Vector3.ZERO


func run(m: Node) -> String:
	main = m
	tree = main.get_tree()
	player = main.get("player")
	gen = main.get("terrain_gen")
	var rounds := Rounds.DEFAULT_ROUNDS
	rng.seed = 7
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--rounds="):
			rounds = int(arg.trim_prefix("--rounds="))
		elif arg.begins_with("--rounds-seed="):
			rng.seed = int(arg.trim_prefix("--rounds-seed="))
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED and (main.get("nodes") as Node).get_child_count() > 0:
			break
	player.died.connect(func() -> void: deaths += 1)
	for r in rounds:
		round_no = r + 1
		for step: String in Rounds.STEPS:
			var said: String = await call("_" + step)
			_log(step, said)
			_look(step)
			if issues.size() >= 5:
				break
		if issues.size() >= 5:
			break
	Engine.time_scale = 1.0
	if deaths > meant_deaths:
		issues.append("the pilot died %d times in fair play" % (deaths - meant_deaths))
	return "; ".join(issues)


func _log(step: String, said: String) -> void:
	print("round %d %s: %s" % [round_no, step, said])


## The pilot and world after a step, against Rounds.problems.
func _look(step: String) -> void:
	var p := player.global_position
	var v := player.vitals
	var s := {"position": p, "ground": gen.height(p.x, p.z), "health": v.health, "max_health": v.max_health,
		"oxygen": v.oxygen, "max_oxygen": v.max_oxygen, "stamina": v.stamina, "max_stamina": v.max_stamina,
		"heat": v.heat, "inventory": player.inventory}
	for problem in Rounds.problems(s):
		issues.append("round %d after %s: %s" % [round_no, step, problem])


func _stand(at: Vector3) -> void:
	player.global_position = Vector3(at.x, gen.height(at.x, at.z) + 0.3, at.z)
	player.velocity = Vector3.ZERO


func _face(at: Vector3) -> void:
	var look := at - player.global_position
	player.view_yaw = atan2(-look.x, -look.z)
	player.view_pitch = -0.35


func _frames(n: int) -> void:
	for f in n:
		await tree.physics_frame


func _mine() -> String:
	var nodes: NodeField = main.get("nodes")
	var stone := Inventory.count(player.inventory, "stone")
	var broke := 0
	for n in 2:
		var target: StaticBody3D = null
		for body: Node in nodes.get_children():
			if body.get_meta("kind") == "rock" and not nodes.mined.has(body.get_meta("node_id")):
				if target == null or (body as Node3D).global_position.distance_to(player.global_position) < target.global_position.distance_to(player.global_position):
					target = body
		if target == null:
			return "no boulder left near"
		var id: String = target.get_meta("node_id")
		var to := target.global_position
		_stand(to + Vector3(to.x - player.global_position.x, 0, to.z - player.global_position.z).normalized() * -2.0)
		_face(to)
		await _frames(20)
		for swing in 20:
			player.vitals.stamina = player.vitals.max_stamina
			player.call("_try_swing")
			await tree.create_timer(0.8).timeout
			if nodes.mined.has(id):
				broke += 1
				break
		if not nodes.mined.has(id):
			issues.append("round %d mine: boulder %s never broke" % [round_no, id])
	var got := Inventory.count(player.inventory, "stone") - stone
	if broke > 0 and got <= 0:
		issues.append("round %d mine: broke %d boulders, got no stone" % [round_no, broke])
	return "broke %d, +%d stone" % [broke, got]


func _build() -> String:
	var base: Base = main.get("base")
	var pod: Node3D = main.get("pod")
	# Every round builds by the fabricator placed in the first, a few cells further along each time.
	if round_no == 1:
		_yard = pod.global_position + Vector3(-16, 0, 10)
	_stand(_yard + Vector3(VoidBuild.CELL * 2.0 * ((round_no - 1) % 4), 0, VoidBuild.CELL * 2.0 * ((round_no - 1) / 4)))
	await _frames(10)
	# The bot isn't here to grind: it tops up what building takes, to exercise building itself.
	for id: String in {"stone": 60, "iron_ingot": 10, "iron_ore": 10, "copper_ingot": 4, "ice": 4}:
		if Inventory.count(player.inventory, id) < 20:
			player.inventory = Inventory.add(player.inventory, id, 20)
	if round_no == 1:
		main.call("_on_craft", "fabricator_kit")
		if Inventory.count(player.inventory, "fabricator_kit") < 1:
			issues.append("round 1 build: crafting a fabricator kit gave none")
			return "no kit"
		player.view_yaw = PI
		main.call("_on_place", "fabricator_kit")
		await _frames(10)
		if Inventory.count(player.inventory, "fabricator_kit") > 0:
			issues.append("round 1 build: the fabricator kit wasn't placed")
	var before := base.pieces.size()
	main.set("build_mode", true)
	main.set("_build_kind", "floor")
	player.view_yaw = 0.0
	player.view_pitch = -1.0
	await _frames(10)
	var placed := 0
	for n in 3:
		var aim: Dictionary = main.call("_aim_point")
		if aim.is_empty():
			break
		var mid := VoidBuild.cell_centre(VoidBuild.cell_of(aim.position))
		player.global_position += Vector3(mid.x - aim.position.x, 0, mid.y - aim.position.z)
		await _frames(10)
		if main.call("place_aimed"):
			placed += 1
		player.global_position += Vector3(VoidBuild.CELL, 0, 0)
		await _frames(10)
	main.set("build_mode", false)
	if placed == 0:
		issues.append("round %d build: no floor went down beside the fabricator" % round_no)
	return "%d floors, %d pieces in all, %d stations" % [placed, base.pieces.size(), (main.get("stations") as Array).size()]


func _eat() -> String:
	player.inventory = Inventory.add(player.inventory, "ration", 1)
	player.vitals.health = player.vitals.max_health * 0.5
	var before := player.vitals.health
	var ate := player.eat()
	if ate == "":
		return "had nothing it could eat (meals full)"
	await tree.create_timer(1.0).timeout
	if player.vitals.health <= before:
		issues.append("round %d eat: %s didn't heal (%.1f → %.1f)" % [round_no, ate, before, player.vitals.health])
	return "ate %s" % ate


func _trek() -> String:
	var pod: Node3D = main.get("pod")
	var home := pod.global_position + Vector3(4, 0, 4)
	var dir := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
	player.vitals.oxygen = player.vitals.max_oxygen
	# Four times the clock, so a trip's air drains in a few seconds of the bot's time.
	Engine.time_scale = 4.0
	var lowest := player.vitals.oxygen
	# At a run, as a pilot would cover it: each physics step moves as far as the game's time has gone.
	for leg: float in [1.0, -1.0]:
		var gone := 0.0
		while gone < Rounds.TREK and not player.dead:
			await tree.physics_frame
			# The physics step's delta is already the scaled one.
			gone += FootMotor.RUN_SPEED * tree.root.get_physics_process_delta_time()
			_stand(home + dir * (gone if leg > 0 else Rounds.TREK - gone))
			lowest = minf(lowest, player.vitals.oxygen)
		if player.dead:
			break
	_stand(home)
	await tree.create_timer(2.0).timeout
	Engine.time_scale = 1.0
	if player.dead:
		await _recover()
		return "died out on the trek"
	if lowest >= player.vitals.max_oxygen - 0.01:
		issues.append("round %d trek: %.0f m out, the suit's air never drained" % [round_no, Rounds.TREK])
	if player.vitals.oxygen <= lowest + 0.01:
		issues.append("round %d trek: back by the pod, the air didn't refill (%.1f)" % [round_no, player.vitals.oxygen])
	return "%.0f m out toward %s, air down to %.0f, back to %.0f" % [Rounds.TREK, dir, lowest, player.vitals.oxygen]


func _fight() -> String:
	var at := player.global_position + Vector3(0, 0, -6)
	var c: Creature = main.call("spawn_creature", "crawler", Vector3(at.x, gen.height(at.x, at.z) + 0.5, at.z))
	if c == null:
		issues.append("round %d fight: no crawler spawned" % round_no)
		return "no crawler"
	player.vitals.health = player.vitals.max_health
	var swings := 0
	for i in 40:
		if not is_instance_valid(c) or c.hp <= 0.0:
			break
		_face(c.global_position)
		player.view_pitch = -0.2
		if player.global_position.distance_to(c.global_position) > 2.2:
			_stand(c.global_position + (player.global_position - c.global_position).normalized() * 1.8)
		player.vitals.stamina = player.vitals.max_stamina
		player.call("_try_swing")
		swings += 1
		await tree.create_timer(0.7).timeout
		if player.dead:
			break
	if player.dead:
		await _recover()
		return "the crawler killed the pilot"
	var alive := is_instance_valid(c) and c.hp > 0.0
	if alive:
		issues.append("round %d fight: a crawler still stood after %d swings (hp %.0f)" % [round_no, swings, c.hp])
	return "%d swings, health %.0f of %.0f" % [swings, player.vitals.health, player.vitals.max_health]


## Back on its feet after a death (the game respawns the pilot), so the rounds go on.
func _recover() -> void:
	for i in 600:
		if not player.dead:
			return
		await tree.process_frame


func _save() -> String:
	var save: SaveData = main.get("save")
	main.call("_gather_save")
	var a := save.to_dict()
	var read := SaveData.parse(save.to_json())
	var back: SaveData = read.data
	if back == null:
		issues.append("round %d save: the save didn't read back: %s" % [round_no, read.get("error", "")])
		return "unreadable"
	var drift := Rounds.save_drift(JSON.parse_string(JSON.stringify(a)), JSON.parse_string(JSON.stringify(back.to_dict())))
	if drift != "":
		issues.append("round %d save: %s" % [round_no, drift])
	return "%d bytes, %s" % [save.to_json().length(), "round-trips" if drift == "" else drift]


## Walks out until the suit's air is gone, falls, comes back to life, walks to the pack it dropped and takes
## everything back.
## (On Frontier and Ironman each fall leaves the pilot weaker for a while, Hardship.after_death, so max
## health shrinks round by round; that is the design, not a fault.)
func _lost() -> String:
	var pod: Node3D = main.get("pod")
	var home := pod.global_position + Vector3(4, 0, 4)
	var dir := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
	var carried := player.inventory.duplicate()
	var before := deaths
	meant_deaths += 1
	Engine.time_scale = 8.0
	var gone := 0.0
	var fell_at := Vector3.ZERO
	while deaths == before and gone < 3000.0:
		await tree.physics_frame
		gone += FootMotor.RUN_SPEED * tree.root.get_physics_process_delta_time()
		_stand(home + dir * gone)
	fell_at = player.global_position
	Engine.time_scale = 1.0
	if deaths == before:
		meant_deaths -= 1
		issues.append("round %d lost: %.0f m out and the air never ran out" % [round_no, gone])
		return "never fell"
	await _recover()
	await tree.create_timer(1.0).timeout
	var caches: Array = main.get("caches")
	var mine: Array = caches.filter(func(c: Cache) -> bool: return c.global_position.distance_to(fell_at) < 20.0)
	if mine.is_empty():
		issues.append("round %d lost: fell %.0f m out and left no pack there (%d packs about)" % [round_no, gone, caches.size()])
		return "no pack"
	var pack: Cache = mine[0]
	player.vitals.oxygen = player.vitals.max_oxygen
	_stand(pack.global_position + Vector3(0.5, 0, 0))
	await tree.create_timer(1.0).timeout
	if is_instance_valid(pack) and (main.get("caches") as Array).has(pack):
		issues.append("round %d lost: walking up to the pack didn't take it" % round_no)
		return "pack left lying"
	for id: String in carried:
		if Inventory.count(player.inventory, id) < int(carried[id]):
			issues.append("round %d lost: %s %d before the fall, %d after taking the pack" % [round_no, id, carried[id], Inventory.count(player.inventory, id)])
	_stand(home)
	await tree.create_timer(1.0).timeout
	return "fell %.0f m out, took the pack back" % gone
