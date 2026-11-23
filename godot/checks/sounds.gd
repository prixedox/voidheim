## The sound pass in the real game: a crawler's wind-up chitters and a stalker's rasps, a burrower surfaces
## with a rumble, a breach warbles, low air and cold beep, a storm howls, and the suit's breathing quickens
## with a sprint.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var audio: Audio = main.get("audio")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.global_position = Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	await tree.create_timer(0.5).timeout
	var calm := audio.loop_now("breath")
	var calm_rate: float = (audio.get("_loops").breath as AudioStreamPlayer).pitch_scale
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await tree.create_timer(1.0).timeout
	var hard_rate: float = (audio.get("_loops").breath as AudioStreamPlayer).pitch_scale
	var hard := audio.loop_now("breath")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	if hard_rate <= calm_rate + 0.3 or hard <= calm:
		return "sprinting left the breathing at rate %.2f, level %.2f (calm %.2f, %.2f)" % [hard_rate, hard, calm_rate, calm]
	for kind: String in ["crawler", "stalker"]:
		var c: Creature = main.call("spawn_creature", kind, player.global_position + Vector3(0, 0, -2.0))
		for i in 240:
			await tree.physics_frame
			player.vitals.health = 100.0
			if audio.heard.has(Creatures.windup_sound(kind)):
				break
		c.queue_free()
		if not audio.heard.has(Creatures.windup_sound(kind)):
			return "a %s wound up without its %s" % [kind, Creatures.windup_sound(kind)]
	var burrower: Creature = main.call("spawn_creature", "crawler", player.global_position + Vector3(0, 0, -12.0))
	await tree.physics_frame
	burrower.call("_enter", Creature.State.BURROW)
	for i in 600:
		await tree.physics_frame
		player.vitals.health = 100.0
		if audio.heard.has("rumble"):
			break
	burrower.queue_free()
	if not audio.heard.has("rumble"):
		return "a burrower surfaced without a rumble"
	player.call("_crack")
	await tree.process_frame
	if not audio.heard.has("alarm_breach"):
		return "a breach made no alarm"
	player.vitals.breach = 0
	player.vitals.oxygen = 8.0
	await tree.create_timer(0.6).timeout
	if not audio.heard.has("alarm_air"):
		return "the air running out made no alarm"
	player.vitals.oxygen = player.vitals.max_oxygen
	# Midnight on a dead moon, the suit's warmth nearly gone.
	(main.get("sky") as SkyCycle).time = SkyCycle.DAY_SECONDS * 2.0
	main.set("planet", {"heat": 0.0, "pressure": 0.0, "oxygen": 0.0, "biomass": 0.0})
	player.vitals.heat = 1.0
	await tree.create_timer(0.8).timeout
	if not audio.heard.has("alarm_cold"):
		return "the cold getting in made no alarm (heat %.1f, warm %s)" % [player.vitals.heat, player.warm]
	return ""
