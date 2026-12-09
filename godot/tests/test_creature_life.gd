extends TestCase


func test_crawlers_come_in_packs_grazers_in_herds_the_rest_alone() -> void:
	for roll: float in [0.0, 0.5, 0.99]:
		var pack := Creatures.band_size("crawler", false, roll)
		check(pack >= 2 and pack <= 3, "a day pack of %d crawlers" % pack)
		check(Creatures.band_size("night_crawler", true, roll) <= 4, "a night pack over 4")
		var herd := Creatures.band_size("grazer", false, roll)
		check(herd >= 3 and herd <= 5, "a herd of %d" % herd)
		check(Creatures.band_size("stalker", true, roll) == 1, "stalkers in a pack")
		check(Creatures.band_size("queen", false, roll) == 1, "a boss in a pack")


func test_only_crawlers_burrow_and_only_from_a_distance() -> void:
	check(Creatures.burrows("crawler", 10.0, 0.0), "a crawler 10 m off never burrows")
	check(not Creatures.burrows("crawler", 3.0, 0.0), "a crawler burrowed from 3 m, too close to show its dust")
	check(not Creatures.burrows("crawler", 10.0, Creatures.BURROW_CHANCE + 0.01), "burrowed past its chance")
	check(not Creatures.burrows("stalker", 10.0, 0.0), "a stalker burrowed")


## Fairness: a surfacing crawler's dust shows a full second before it can even start its wind-up.
func test_surfacing_is_announced_long_enough() -> void:
	check(Creatures.EMERGE_TIME >= 1.0, "surfacing takes only %.1f s" % Creatures.EMERGE_TIME)


func test_circling_goes_round_and_keeps_to_the_ring() -> void:
	var prey := Vector3(10, 0, 10)
	var on := Creatures.circle_move(prey + Vector3(5, 0, 0), prey, 5.0, 1.0)
	check(absf(on.x) < 0.01 and on.z > 0.99, "on the ring it went %s, not round" % on)
	var back := Creatures.circle_move(prey + Vector3(5, 0, 0), prey, 5.0, -1.0)
	check(back.z < -0.99, "the other spin went %s" % back)
	var far := Creatures.circle_move(prey + Vector3(20, 0, 0), prey, 5.0, 1.0)
	check(far.x < -0.5, "far out it didn't close in: %s" % far)
	var near := Creatures.circle_move(prey + Vector3(1, 0, 0), prey, 5.0, 1.0)
	check(near.x > 0.5, "too close it didn't back off: %s" % near)


func test_the_bestiary_walks_at_a_wandering_pace() -> void:
	# v14 Q1: the journal's turntable walks each creature in place at its wandering pace, the same pace it
	# ambles at in the world: a gait, not a standstill or a run.
	for kind: String in Creatures.DEFS:
		var pace := Creatures.wander_speed(kind)
		var full := float(Creatures.DEFS[kind].speed)
		check(pace > 0.0 and pace < full * 0.5, "%s wanders at %s of %s m/s" % [kind, pace, full])
