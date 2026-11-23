extends TestCase


func test_a_blow_from_the_left_leans_it_right() -> void:
	var r := Creatures.recoil(Vector2(-1, 0), 1.0)
	check(r.y < 0.0, "a blow from the left rolls it %s" % r.y)
	check(is_zero_approx(r.x), "a blow from the side pitches it %s" % r.x)


func test_a_blow_from_ahead_rears_it_back() -> void:
	var r := Creatures.recoil(Vector2(0, 1), 1.0)
	check(r.x < 0.0, "a blow from ahead pitches it %s" % r.x)
	check(r.z > 0.0, "a blow doesn't shove it")


func test_recoil_grows_with_power() -> void:
	check(Creatures.recoil(Vector2(1, 0), 1.0).y > Creatures.recoil(Vector2(1, 0), 0.4).y, "a harder blow rocks it less")
	check(Creatures.recoil(Vector2(1, 0), 0.0) == Vector3.ZERO, "no blow still rocks it")


func test_power_by_share_of_health_and_heavy() -> void:
	var graze := Creatures.recoil_power(1.0, 100.0, 1.0)
	var big := Creatures.recoil_power(30.0, 100.0, 1.0)
	check(is_equal_approx(graze, 0.4), "a graze rocks at %s, not the floor 0.4" % graze)
	check(big > graze, "a big blow rocks no harder")
	check(Creatures.recoil_power(8.0, 100.0, 2.5) > Creatures.recoil_power(8.0, 100.0, 1.0), "a heavy swing rocks no harder")
	check(Creatures.recoil_power(1000.0, 100.0, 2.5) <= 1.0, "power above 1")


func test_limp_only_when_badly_hurt() -> void:
	check(not Creatures.limping(100.0, 100.0), "limps at full health")
	check(not Creatures.limping(40.0, 100.0), "limps at 40%")
	check(Creatures.limping(30.0, 100.0), "doesn't limp at 30%")
	check(not Creatures.limping(0.0, 100.0), "a dead one limps")


func test_lunge_snaps_out_overshoots_back_and_settles() -> void:
	check(Creatures.lunge(0.0) == 0.0, "starts at %s" % Creatures.lunge(0.0))
	check_near(Creatures.lunge(Creatures.LUNGE_SNAP), Creatures.LUNGE, 0.01, "full reach at the snap")
	check(Creatures.lunge(Creatures.LUNGE_SNAP * 0.5) > Creatures.LUNGE * 0.5, "the snap eases in instead of out")
	var dipped := false
	for i in 40:
		var t := Creatures.LUNGE_SNAP + (Creatures.LUNGE_END - Creatures.LUNGE_SNAP) * i / 40.0
		dipped = dipped or Creatures.lunge(t) < 0.0
	check(dipped, "it never dips behind rest on the way back")
	check(Creatures.lunge(Creatures.LUNGE_END) == 0.0, "doesn't settle at rest")
