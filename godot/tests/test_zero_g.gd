extends TestCase


## Only a void world's open void floats you, and there the pull is faint.
func test_floating_and_pull() -> void:
	check(ZeroG.floating(true, false, true), "off a shard over the void doesn't float")
	check(not ZeroG.floating(true, true, true) and not ZeroG.floating(true, false, false), "standing, or over a shard, floats")
	check(not ZeroG.floating(false, false, true), "a world with ground below everywhere floats")
	var g := 9.8 * 0.25
	check(ZeroG.pull(g, false) == g, "the pull changed on a shard")
	var drift := ZeroG.pull(g, true)
	check(drift > 0.0 and drift < g * 0.1, "drift pull %s isn't faint" % drift)
	# From the shards' tops a drifter takes a while to sink to the void's killing depth, time to jet back.
	var secs := sqrt(2.0 * absf(TerrainGen.VOID_DEPTH) / drift)
	check(secs > 20.0, "a drifter sinks to the dark in %.0f s" % secs)


## The sticks nudge but don't brake a drift; the jet thrusts to a top speed; a push always leaves the rock.
func test_moves() -> void:
	var drift := Vector3(5, 0, 0)
	check(ZeroG.nudge(drift, Vector3.ZERO, 0.1) == drift, "no stick changed the drift")
	check(ZeroG.nudge(drift, Vector3.RIGHT, 0.1) == drift, "the sticks pushed past their top speed")
	var v := Vector3.ZERO
	for i in 100:
		v = ZeroG.nudge(v, Vector3.FORWARD, 0.05)
	check(is_equal_approx(v.length(), ZeroG.NUDGE_TOP), "nudged to %s" % v)
	v = Vector3.ZERO
	for i in 200:
		v = ZeroG.thrust(v, Vector3(0, 2, 0), 0.05)
	check(is_equal_approx(v.y, ZeroG.JET_TOP) and v.x == 0.0, "thrust to %s" % v)
	# Thrust across a drift turns it.
	v = ZeroG.thrust(Vector3(6, 0, 0), Vector3(0, 0, 1), 0.5)
	check(v.x == 6.0 and v.z > 0.0, "thrust across a drift gave %s" % v)
	for look: Vector3 in [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0.3, 0.2), Vector3(0.3, 0.9, 0)]:
		var off := ZeroG.push_off(Vector3(1, 0, 0), look)
		check(off.x > 0.0 and is_equal_approx(off.length(), ZeroG.PUSH_SPEED), "push off looking %s gave %s" % [look, off])
	check(ZeroG.push_off(Vector3(1, 0, 0), Vector3(0.6, 0.8, 0)).y > 0.5, "pushing off looking up and out didn't go up")
