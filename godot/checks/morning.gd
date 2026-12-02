## A daily rhythm in the real game (v13 Z4): a night slept through in a bed wakes to a morning card with the
## day and the world's share in colour, the next against the last, and the air spots bloom out again.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var base: Base = main.get("base")
	var sky: SkyCycle = main.get("sky")
	var hud: Hud = main.get("hud")
	var save: SaveData = main.get("save")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var c := VoidBuild.cell_of(player.global_position + Vector3(12, 0, 0))
	var y := base.level_for("cell:%d:%d" % [c.x, c.y], main.call("_cell_ground", "cell:%d:%d" % [c.x, c.y]))
	for dx in 2:
		base.place("cell:%d:%d" % [c.x + dx, c.y], "floor", y)
		base.place("roof:%d:%d" % [c.x + dx, c.y], "roof", y)
		base.place("h:%d:%d" % [c.x + dx, c.y], "wall", y)
		base.place("h:%d:%d" % [c.x + dx, c.y + 1], "wall", y)
	base.place("v:%d:%d" % [c.x, c.y], "wall", y)
	base.place("v:%d:%d" % [c.x + 2, c.y], "wall", y)
	var bed := "device:%d:%d" % [c.x, c.y]
	base.place(bed, "bed", y)
	base.place("device:%d:%d" % [c.x + 1, c.y], "o2_generator", y)
	var mornings := int(main.get("mornings"))
	sky.time = SkyCycle.DAY_SECONDS * 4.0
	await tree.create_timer(0.5).timeout
	hud.clear_tips()
	main.call("_use_bed", bed)
	if int(main.get("mornings")) != mornings + 1:
		return "a night slept through woke to no morning"
	if not hud.tip_showing().begins_with("MORNING, DAY %d" % Daily.day(sky.time)) or not hud.tip_showing().contains("in colour"):
		return "the morning card: '%s'" % hud.tip_showing()
	if Daily.last_dawn(save.stats, save.body) < 0.0:
		return "the morning's colour wasn't kept for the next"
	# Every air spot comes alive again now, so it blooms out from nothing.
	var alive: Dictionary = main.get("_air_alive")
	var now: float = main.get("_clock")
	if alive.is_empty() or alive.values().any(func(t: float) -> bool: return t < now):
		return "the air didn't bloom out again at morning: %s at %s" % [alive, now]
	# The next night: the card weighs the morning against the last.
	sky.time = floorf(sky.time / SkyCycle.DAY_SECONDS + 1.0) * SkyCycle.DAY_SECONDS
	player.global_position = (base.get("_nodes")[bed] as Node3D).global_position + Vector3(VoidBuild.CELL, 0.8, 0)
	await tree.create_timer(0.5).timeout
	hud.clear_tips()
	main.call("_use_bed", bed)
	if int(main.get("mornings")) != mornings + 2 or not hud.tip_showing().contains("the last morning"):
		return "the second morning isn't weighed against the first: '%s'" % hud.tip_showing()
	return ""
