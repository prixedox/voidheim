## Hardship in the real game. On Frontier, a fall drops the pack, collapses the pilot and wakes them at
## the pod weakened, and the weakness wears off. On Ironman, a second fall loses the first pack. On
## Pioneer, a fall keeps everything, and blows land at half strength. Dying of the cold kills (it once left
## the pilot walking at 0 health) and the death message says how to stay warm.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var save: SaveData = main.get("save")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	if save.difficulty != "frontier":
		return "a new world started as %s, not Frontier" % save.difficulty
	player.global_position = Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	await tree.create_timer(0.3).timeout
	player.inventory = {"hand_drill": 1, "stone": 9}
	await _die(main, player, 30.0)
	if (main.get("caches") as Array).size() != 1 or player.inventory != {"hand_drill": 1}:
		return "Frontier fall: caches %d, pack %s" % [(main.get("caches") as Array).size(), player.inventory]
	if int(player.trauma.stacks) != 1:
		return "woke without Trauma: %s" % [player.trauma]
	await tree.create_timer(0.5).timeout
	if player.vitals.max_health > 100.0 * (1.0 - Hardship.TRAUMA_PER_STACK) + 0.5:
		return "Trauma left max health at %.0f" % player.vitals.max_health
	player.trauma = {"stacks": 1, "left": 0.2}
	await tree.create_timer(0.5).timeout
	if player.trauma != Hardship.none() or player.vitals.max_health < 99.0:
		return "Trauma didn't wear off: %s, max health %.0f" % [player.trauma, player.vitals.max_health]
	# Ironman: falling again with the first pack still out there loses it.
	save.difficulty = "ironman"
	player.inventory = {"hand_drill": 1, "ice": 3}
	await _die(main, player, 60.0)
	var caches: Array = main.get("caches")
	if caches.size() != 1 or not (caches[0] as Cache).items.has("ice"):
		return "Ironman second fall: caches %s" % [caches.map(func(c: Cache) -> Dictionary: return c.items)]
	# Pioneer: nothing dropped, no Trauma, half damage.
	save.difficulty = "pioneer"
	player.trauma = Hardship.none()
	player.damage_scale = float(Hardship.MODES.pioneer.damage)
	player.inventory = {"hand_drill": 1, "glass": 2}
	var health := player.vitals.health
	player.receive_hit(20.0, player.global_position + Vector3(0, 1, -2))
	if not is_equal_approx(health - player.vitals.health, 10.0):
		return "Pioneer took %.1f from a 20 blow" % (health - player.vitals.health)
	await _die(main, player, 90.0)
	if player.inventory != {"hand_drill": 1, "glass": 2} or int(player.trauma.stacks) != 0:
		return "Pioneer fall: pack %s, trauma %s" % [player.inventory, player.trauma]
	var sky: SkyCycle = main.get("sky")
	sky.time = SkyCycle.DAY_SECONDS * 3.0
	player.global_position = Vector3(60, gen.height(60.0, 120.0) + 0.3, 120)
	await tree.create_timer(0.3).timeout
	var hud: Hud = main.get("hud")
	# Already told how the cold works, so the death message is the hint showing.
	if not save.told.has("cold_" + save.body):
		save.told.append("cold_" + save.body)
	hud.clear_tips()
	player.vitals.heat = 0.0
	player.vitals.health = 1.0
	for i in 60:
		await tree.create_timer(0.05).timeout
		if player.dead:
			break
	if not player.dead:
		return "out of heat at midnight with 1 health, the pilot is still up (health %.2f, heat %.1f)" % [player.vitals.health, player.vitals.heat]
	await tree.process_frame
	if hud.tip_showing() != Hints.death("cold", save.body):
		return "dying of the cold said \"%s\", not how to keep warm" % hud.tip_showing()
	await tree.create_timer(3.2).timeout
	return ""


## Fall far from the pod at `z`, a spot of its own, so no fall lands on an earlier pack.
func _die(main: Node, player: VoidPlayer, z: float) -> void:
	var gen: TerrainGen = main.get("terrain_gen")
	player.global_position = Vector3(60, gen.height(60.0, z) + 0.3, z)
	await main.get_tree().create_timer(0.2).timeout
	player.vitals.health = 1.0
	player.receive_hit(1000.0, player.global_position + Vector3(0, 1, -2))
	if not player.dead:
		push_error("the pilot didn't die")
	await main.get_tree().create_timer(3.2).timeout
