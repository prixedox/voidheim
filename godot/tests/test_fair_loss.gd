extends TestCase


func test_a_dropped_pack_keeps_a_little_colour() -> void:
	var packs: Array[Vector2] = [Vector2(40, -12), Vector2(-300, 90)]
	var spots := Breath.pack_spots(packs)
	check(spots.size() == 2 and spots[0] == Vector3(40, -12, Breath.PACK_RADIUS), "pack spots: %s" % [spots])
	check(Breath.PACK_RADIUS < Breath.SPOT_RADIUS * 0.5, "a pack's colour as wide as air")
	check(Breath.pack_spots([]).is_empty(), "colour with no pack")


func test_packs_recovered_are_counted() -> void:
	check(Journal.STATS.any(func(s: Array) -> bool: return s[0] == "recovered"), "the Stats page doesn't count packs recovered")
	var stats := Journal.bump({}, "recovered")
	check(Journal.shown("recovered", stats) == "1", Journal.shown("recovered", stats))
