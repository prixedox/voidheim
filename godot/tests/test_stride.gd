extends TestCase

const DT := 1.0 / 60.0


func test_turn_is_an_arc_that_keeps_speed() -> void:
	var v := Stride.planar(Vector3(0, 0, 5), Vector3.RIGHT, 5.0, DT)
	check_near(v.length(), 5.0, 0.01, "no braking on a right-angle turn")
	check_near(Vector3.BACK.angle_to(v), Stride.TURN_RATE * DT, 0.001, "heading swings at TURN_RATE")


func test_reversal_brakes_then_pivots() -> void:
	var v := Vector3(0, 0, 5)
	for i in 60:
		var before := v
		v = Stride.planar(v, Vector3.FORWARD, 5.0, DT)
		if before.z > 0.0 and v.z <= 0.0:
			check(before.length() < Stride.PIVOT_SPEED, "flips round only once nearly stopped, not at %s" % before)
	check(v.z < -4.0, "running the other way within a second: %s" % v)


func test_starts_and_stops_take_a_moment() -> void:
	var v := Stride.planar(Vector3.ZERO, Vector3.LEFT, 5.0, DT)
	check_near(v.length(), Stride.ACCEL * DT, 0.001, "one tick of acceleration")
	for i in 30:
		v = Stride.planar(v, Vector3.LEFT, 5.0, DT)
	check_near(v.length(), 5.0, 0.001, "full speed within half a second")
	for i in 30:
		v = Stride.planar(v, Vector3.ZERO, 5.0, DT)
	check_near(v.length(), 0.0, 0.001, "stopped within half a second")
