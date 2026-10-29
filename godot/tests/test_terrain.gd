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
