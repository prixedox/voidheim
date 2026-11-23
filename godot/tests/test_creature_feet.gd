extends TestCase


func test_a_body_leans_with_the_slope() -> void:
	# Ground rising 0.3 m per metre toward +z, and 0.1 per metre toward +x.
	var ground := func(x: float, z: float) -> float: return 0.3 * z + 0.1 * x
	var uphill := Creatures.slope_lean(ground, Vector3.ZERO, Vector3(0, 0, 1), Vector3(1, 0, 0), 1.0)
	check_near(uphill.x, -atan(0.3), 0.001, "facing uphill pitched %.3f" % uphill.x)
	check_near(uphill.y, atan(0.1), 0.001, "rolled %.3f" % uphill.y)
	var flat := Creatures.slope_lean(func(_x: float, _z: float) -> float: return 5.0, Vector3.ZERO, Vector3(0, 0, 1), Vector3(1, 0, 0), 2.0)
	check(flat == Vector2.ZERO, "flat ground leaned %s" % flat)
	var cliff := Creatures.slope_lean(func(_x: float, z: float) -> float: return -10.0 * z, Vector3.ZERO, Vector3(0, 0, 1), Vector3(1, 0, 0), 1.0)
	check_near(cliff.x, Creatures.MAX_LEAN, 0.001, "a cliff pitched past the limit: %.3f" % cliff.x)


func test_a_folded_leg_keeps_its_foot_under_the_hip_at_the_asked_reach() -> void:
	var upper := 0.27
	var lower := 0.35
	for reach: float in [0.62, 0.5, 0.4]:
		var f := Creatures.knee_fold(upper, lower, reach)
		# Down is -y; the thigh swings forward (+z) by f.x and the shin bends back by f.y from it.
		var knee := Vector2(sin(f.x), -cos(f.x)) * upper
		var foot := knee + Vector2(sin(f.x - f.y), -cos(f.x - f.y)) * lower
		check_near(foot.x, 0.0, 0.001, "reach %.2f: foot %.3f m off under the hip" % [reach, foot.x])
		check_near(-foot.y, reach, 0.001, "reach %.2f came out %.3f" % [reach, -foot.y])
	check(Creatures.knee_fold(upper, lower, 0.62) == Vector2.ZERO, "a straight leg folded %s" % Creatures.knee_fold(upper, lower, 0.62))
