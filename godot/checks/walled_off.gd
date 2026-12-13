## v14 PT18: walls keep creatures out. A pilot in a sealed room (floor, walls, roof, oxygen generator)
## isn't hurt by a spitter outside, though its globs come down on where the pilot stands; out in the open
## the same spitter's glob hurts. A crawler outside a shut airlock stays out (the airlock's bar, v14 PT18),
## and the pilot walks through the same door.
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
	# Throws are counted by the wind-up turning to recovery: a glob stopped by the room's walls or roof
	# (v14 PT15) never strikes, so the struck signal can't count them.
	var landed := [0]
	var was := [spitter.state]
	var count_throw := func() -> void:
		if spitter.state == Creature.State.RECOVER and was[0] == Creature.State.WINDUP:
			landed[0] += 1
		was[0] = spitter.state
	var worst := 0.0
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 20000 and landed[0] < 2:
		var hp := player.vitals.health
		await tree.physics_frame
		count_throw.call()
		worst = maxf(worst, hp - player.vitals.health)
		player.global_position = Vector3(inside.x, player.global_position.y, inside.z)
	# The last glob is still in the air: give it time to land.
	for i in 90:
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
	while Time.get_ticks_msec() - started < 20000 and worst < 1.0:
		var hp := player.vitals.health
		await tree.physics_frame
		count_throw.call()
		worst = maxf(worst, hp - player.vitals.health)
		player.global_position = Vector3(open.x, player.global_position.y, open.z)
	spitter.queue_free()
	if worst < 1.0:
		return "a spitter's glob didn't hurt a pilot in the open (%d landed)" % landed[0]
	return await _airlock(main, player, base)


## A 4-cell room 16 m the other way with an airlock in its west wall; the pilot at its far end (out of the
## door's reach, so it stays shut) and a crawler 3 m outside the airlock, hunting the pilot.
func _airlock(main: Node, player: VoidPlayer, base: Base) -> String:
	var tree := main.get_tree()
	var c := VoidBuild.cell_of(player.global_position + Vector3(0, 0, 16))
	var y := 0.0
	for dx in 4:
		var k := "cell:%d:%d" % [c.x + dx, c.y]
		y = maxf(y, base.level_for(k, main.call("_cell_ground", k)))
	for dx in 4:
		base.place("cell:%d:%d" % [c.x + dx, c.y], "floor", y)
		base.place("roof:%d:%d" % [c.x + dx, c.y], "roof", y)
		base.place("h:%d:%d" % [c.x + dx, c.y], "wall", y)
		base.place("h:%d:%d" % [c.x + dx, c.y + 1], "wall", y)
	base.place("v:%d:%d" % [c.x, c.y], "airlock", y)
	base.place("v:%d:%d" % [c.x + 4, c.y], "wall", y)
	base.place("device:%d:%d" % [c.x + 3, c.y], "o2_generator", y)
	var far := VoidBuild.cell_centre(Vector2i(c.x + 2, c.y))
	var inside := Vector3(far.x, y + 0.4, far.y)
	player.global_position = inside
	for i in 20:
		await tree.physics_frame
	if not base.breathable(player.global_position):
		return "the pilot isn't in the airlocked room at %s" % player.global_position
	var door := VoidBuild.cell_centre(Vector2i(c.x, c.y)) - Vector2(VoidBuild.CELL / 2.0, 0)
	var out := Vector3(door.x - 6.0, 0, door.y)
	out.y = main.terrain_gen.height(out.x, out.z) + 0.3
	var crawler: Creature = main.call("spawn_creature", "crawler", out)
	var hp := player.vitals.health
	var got_in := false
	for i in 900:
		await tree.physics_frame
		player.global_position = Vector3(inside.x, player.global_position.y, inside.z)
		if is_instance_valid(crawler) and base.breathable(crawler.global_position + Vector3(0, 0.5, 0)):
			got_in = true
	var near := crawler.global_position.distance_to(out) if is_instance_valid(crawler) else -1.0
	if is_instance_valid(crawler):
		crawler.queue_free()
	if got_in or player.vitals.health < hp - 0.5:
		return "a crawler came in through a shut airlock (hp %.0f -> %.0f)" % [hp, player.vitals.health]
	if near < 0.0:
		return "the crawler outside the airlock was gone before the end"
	# The pilot still walks out through the same door: it opens for them, and the bar never stops them.
	var outside := Vector3(door.x - 2.0, 0, door.y)
	for i in 300:
		var d := outside - player.global_position
		player.view_yaw = atan2(-d.x, -d.z)
		Input.action_press("move_forward")
		await tree.physics_frame
		if Vector2(d.x, d.z).length() < 0.6:
			break
	Input.action_release("move_forward")
	if Vector2(player.global_position.x - outside.x, player.global_position.z - outside.z).length() > 1.0:
		return "the pilot couldn't walk out through the airlock (stopped at %s)" % player.global_position
	return ""
