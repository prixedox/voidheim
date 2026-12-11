## v14 PT18: walls keep creatures out. A pilot in a sealed room (floor, walls, roof, oxygen generator)
## isn't hurt by a spitter outside, though its globs come down on where the pilot stands; out in the open
## the same spitter's glob hurts.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var base: Base = main.get("base")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var c := VoidBuild.cell_of(player.global_position + Vector3(14, 0, 0))
	var y := base.level_for("cell:%d:%d" % [c.x, c.y], main.call("_cell_ground", "cell:%d:%d" % [c.x, c.y]))
	y = maxf(y, base.level_for("cell:%d:%d" % [c.x + 1, c.y], main.call("_cell_ground", "cell:%d:%d" % [c.x + 1, c.y])))
	for dx in 2:
		base.place("cell:%d:%d" % [c.x + dx, c.y], "floor", y)
		base.place("roof:%d:%d" % [c.x + dx, c.y], "roof", y)
		base.place("h:%d:%d" % [c.x + dx, c.y], "wall", y)
		base.place("h:%d:%d" % [c.x + dx, c.y + 1], "wall", y)
	base.place("v:%d:%d" % [c.x, c.y], "wall", y)
	base.place("v:%d:%d" % [c.x + 2, c.y], "wall", y)
	base.place("device:%d:%d" % [c.x, c.y], "o2_generator", y)
	var mid := VoidBuild.cell_centre(Vector2i(c.x + 1, c.y))
	var inside := Vector3(mid.x, y + 0.4, mid.y)
	player.global_position = inside
	for i in 20:
		await tree.physics_frame
	if not base.breathable(player.global_position):
		return "the pilot isn't in a sealed room at %s" % player.global_position
	var spitter: Creature = main.call("spawn_creature", "slag_spitter", inside + Vector3(0, 0, -9))
	var landed := [0]
	spitter.struck.connect(func(_s: Creature, _d: float) -> void: landed[0] += 1)
	var worst := 0.0
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 20000 and landed[0] < 2:
		var hp := player.vitals.health
		await tree.physics_frame
		worst = maxf(worst, hp - player.vitals.health)
		player.global_position = Vector3(inside.x, player.global_position.y, inside.z)
	if landed[0] < 2:
		return "the spitter outside threw only %d globs at the room in 20 s" % landed[0]
	if worst > 0.5:
		return "a spitter outside hurt the pilot in a sealed room through its roof (%.0f in one blow)" % worst
	# Out in the open, beyond the room, the same spitter hurts.
	var open := inside + Vector3(0, 0, 8)
	player.global_position = Vector3(open.x, main.terrain_gen.height(open.x, open.z) + 0.3, open.z)
	landed[0] = 0
	worst = 0.0
	started = Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 20000 and landed[0] < 1:
		var hp := player.vitals.health
		await tree.physics_frame
		worst = maxf(worst, hp - player.vitals.health)
		player.global_position = Vector3(open.x, player.global_position.y, open.z)
	spitter.queue_free()
	if worst < 1.0:
		return "a spitter's glob didn't hurt a pilot in the open (%d landed)" % landed[0]
	return ""
