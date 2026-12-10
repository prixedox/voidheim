extends TestCase


func test_same_seed_same_moon() -> void:
	var a := TerrainGen.new(7)
	var b := TerrainGen.new(7)
	for p: Vector2 in [Vector2(0, 0), Vector2(311, -42), Vector2(-900, 1200)]:
		check(a.height(p.x, p.y) == b.height(p.x, p.y), "height differs at %s" % p)
		check(a.region(p.x, p.y) == b.region(p.x, p.y), "region differs at %s" % p)


func test_landing_site_is_flat_basalt() -> void:
	var t := TerrainGen.new(42)
	var centre := t.height(0, 0)
	for p: Vector2 in [Vector2(5, 0), Vector2(-7, 6), Vector2(0, -10)]:
		check_near(t.height(p.x, p.y), centre, 0.05, "landing ground at %s" % p)
		check(t.region(p.x, p.y) == TerrainGen.Region.BASALT, "landing region at %s" % p)


func test_every_region_appears() -> void:
	var t := TerrainGen.new(3)
	var seen := {}
	for i in 60:
		for j in 60:
			seen[t.region(-1500.0 + i * 50.0, -1500.0 + j * 50.0)] = true
	check(seen.size() == TerrainGen.Region.size(), "regions seen: %s" % [seen.keys()])


func test_heights_stay_in_a_sane_band() -> void:
	var t := TerrainGen.new(11)
	var lo := INF
	var hi := -INF
	for i in 80:
		for j in 80:
			var h := t.height(-1600.0 + i * 40.0, -1600.0 + j * 40.0)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	check(lo > -90.0 and hi < 120.0, "heights span %s … %s" % [lo, hi])
	check(hi - lo > 30.0, "terrain too flat: %s … %s" % [lo, hi])


func test_no_cliffs_between_regions() -> void:
	var t := TerrainGen.new(20261029)
	var worst := 0.0
	var at := Vector2.ZERO
	for j in 40:
		var z := -1400.0 + j * 70.0
		var prev := t.height(-1400.0, z)
		for i in range(1, 1900):
			var x := -1400.0 + i * 1.5
			var h := t.height(x, z)
			if absf(h - prev) > worst:
				worst = absf(h - prev)
				at = Vector2(x, z)
			prev = h
	# 1.5 m apart: steeper than about 63 degrees reads as a cliff.
	check(worst < 3.0, "height jumps %.2f m over 1.5 m at %s" % [worst, at])


func test_digging_sinks_the_ground_and_is_saved() -> void:
	var gen := TerrainGen.new(42)
	var x := 61.3
	var z := -20.2
	var before := gen.height(x, z)
	var aside := gen.height(x + 6.0, z)
	var area := gen.dig(x, z, 1.8, 0.6)
	check(area.has_point(Vector2(x, z)), "the dig's area %s misses its middle" % [area])
	check(before - gen.height(x, z) > 0.3 and before - gen.height(x, z) <= 0.6, "dug %.2f m, not about 0.6" % (before - gen.height(x, z)))
	check(gen.height(x + 6.0, z) == aside, "the ground 6 m off moved")
	for i in 40:
		gen.dig(x, z, 1.8, 0.6)
	check(before - gen.height(x, z) <= TerrainGen.DIG_MAX + 0.001, "dug past DIG_MAX: %.2f" % (before - gen.height(x, z)))
	var s := SaveData.new()
	s.dug = gen.dug_save()
	var back: Dictionary = SaveData.parse(s.to_json())
	check(back.data != null, "a dug world won't load: %s" % [back.error])
	var again := TerrainGen.new(42)
	again.load_dug((back.data as SaveData).dug)
	check(absf(again.height(x, z) - gen.height(x, z)) < 0.02, "the hole wasn't saved: %.2f vs %.2f" % [again.height(x, z), gen.height(x, z)])
	var old: Dictionary = JSON.parse_string(s.to_json())
	old.erase("dug")
	var undug: Dictionary = SaveData.from_dict(old, false)
	check(undug.data != null and (undug.data as SaveData).dug.is_empty(), "a save from before digging isn't undug: %s" % [undug.error])
	for bad: Variant in [[], {"1:2": -1.0}, {"1:2": 0.5}, {"a:2": 10.0}, {"1": 10.0}, {"1:2": 99999.0}]:
		check(not SaveData.valid_dug(bad), "took %s as a dig map" % [bad])


## v14 N2: the finest tiles under the pilot are built before anything else (only they carry collision, and
## the pilot waits on it); otherwise coarse levels first, nearest first.
func test_the_ground_under_the_pilot_is_built_first() -> void:
	var focus := Vector3(10, 0, 10)
	var size := TerrainField.ROOT_SIZE / float(1 << TerrainField.MAX_DEPTH)
	var under := Vector3i(TerrainField.MAX_DEPTH, floori((focus.x + TerrainField.ROOT_SIZE * 0.5) / size), floori((focus.z + TerrainField.ROOT_SIZE * 0.5) / size))
	var far_fine := under + Vector3i(0, 6, 0)
	var coarse := Vector3i(1, 0, 0)
	check(TerrainField.builds_before(under, coarse, focus), "a coarse tile is built before the ground under the pilot")
	check(not TerrainField.builds_before(coarse, under, focus), "the order isn't one way")
	check(TerrainField.builds_before(coarse, far_fine, focus), "a far fine tile is built before a coarse one")
	check(TerrainField.builds_before(Vector3i(2, 2, 2), Vector3i(2, 0, 0), focus), "a far tile of a level is built before a near one")
	check(not TerrainField.builds_before(Vector3i(2, 0, 0), Vector3i(2, 2, 2), focus), "a far tile of a level is built before a near one")
