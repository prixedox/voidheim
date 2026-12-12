## A sealed room shelters from a spitter in the real game (v14 PT15): its globs splash on the walls and
## roof and never reach the pilot inside, while out in the open the same spitter still hits. PT15 found a
## pilot sitting out Cinder's sun in a room worn to death by a Slag Spitter's globs through the roof.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var base: Base = main.get("base")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	main.call("_pose_for_shot", "base")
	var gen_key := ""
	for key: String in base.pieces:
		if base.pieces[key].kind == "o2_generator":
			gen_key = key
	# The base shot's room is three cells by two with the generator in the middle of its back row: stand
	# in the west cell of that row, by the back wall and away from the airlock (east wall, front row).
	var c := VoidBuild._cell_from(gen_key)
	var y := float(base.pieces[gen_key].y)
	var inside := Vector3((c.x - 0.5) * VoidBuild.CELL, y + 0.3, (c.y + 0.5) * VoidBuild.CELL)
	player.global_position = inside
	await tree.create_timer(0.3).timeout
	if not base.breathable(player.global_position):
		return "the pilot isn't in the sealed room at %s" % player.global_position
	# A spitter 10 m out from the back wall, in range and in sight.
	var hits := await _spits(main, player, inside, Vector3(0, 0, 10.0), 3)
	if hits[0] < 3:
		return "the spitter threw %d globs at the room in 30 s" % hits[0]
	if hits[1] > 0:
		return "%d of %d spitter globs hurt the pilot inside a sealed room" % [hits[1], hits[0]]
	# Out in the open, 14 m from the room, the same spitter hits.
	var open := Vector3(inside.x - 14.0, 0, inside.z + 14.0)
	open.y = (main.get("terrain_gen") as TerrainGen).height(open.x, open.z) + 0.3
	player.global_position = open
	var out := await _spits(main, player, open, Vector3(0, 0, 10.0), 3)
	if out[1] == 0:
		return "a spitter never hit a pilot standing in the open (%d globs)" % out[0]
	print("shelter: inside %d globs, %d hits; outside %d globs, %d hits" % [hits[0], hits[1], out[0], out[1]])
	return ""


## Spawn a slag spitter `off` from `at`, hold the pilot there with health topped up, and count its throws
## and the strikes that reached the pilot until it has thrown `n` (30 s at most): [throws, hits].
func _spits(main: Node, player: VoidPlayer, at: Vector3, off: Vector3, n: int) -> Array[int]:
	var tree := main.get_tree()
	var gen: TerrainGen = main.get("terrain_gen")
	var spot := at + off
	spot.y = gen.height(spot.x, spot.z) + 0.5
	var c: Creature = main.call("spawn_creature", "slag_spitter", spot)
	var counts: Array[int] = [0, 0]
	var was := c.state
	var hp_before := player.vitals.health
	c.struck.connect(func(_c: Creature, _d: float) -> void: counts[1] += 1)
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 30000 and counts[0] < n and is_instance_valid(c):
		await tree.physics_frame
		if c.state == Creature.State.RECOVER and was == Creature.State.WINDUP:
			counts[0] += 1
		was = c.state
		player.global_position = at
		player.velocity = Vector3.ZERO
		player.vitals.health = hp_before
	# The last glob is still in the air: give it time to land.
	for i in 90:
		await tree.physics_frame
		player.global_position = at
		player.vitals.health = hp_before
	if is_instance_valid(c):
		c.take_hit(1e6, player.global_position, 1.0)
	return counts
