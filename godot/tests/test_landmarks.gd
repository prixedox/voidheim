extends TestCase


func test_landmarks_spread_from_the_seed_and_keep_clear() -> void:
	var gen := TerrainGen.new(SolarSystem.body_seed(3, "outhold"), "outhold")
	var lair := Vector2(500, 300)
	var marks := Landmarks.of(gen, [lair])
	check(marks.size() > 60 and marks.size() < 160, "%d landmarks" % marks.size())
	check(marks == Landmarks.of(gen, [lair]), "landmarks moved between calls")
	var kinds := {}
	for m: Dictionary in marks:
		kinds[m.kind] = true
		var at := Vector2(m.x, m.z)
		check(at.length() >= Landmarks.CLEAR, "a landmark on the landing site at %s" % at)
		check(at.length() <= TerrainGen.RADIUS - 100.0, "a landmark off the edge at %s" % at)
		check(at.distance_to(lair) >= Landmarks.footprint(m.kind, m.size), "a %s covers the lair" % m.kind)
	check(kinds.size() == Landmarks.KINDS.size(), "kinds placed: %s" % [kinds.keys()])
	# Steering by sight: from the landing site there's something within 400 m in each quarter.
	for q in 4:
		var seen := marks.any(func(m: Dictionary) -> bool:
			var at := Vector2(m.x, m.z)
			return at.length() < 400.0 and int(floor(fposmod(at.angle(), TAU) / (PI / 2))) == q)
		check(seen, "nothing to steer by in quarter %d" % q)
	var other := Landmarks.of(TerrainGen.new(SolarSystem.body_seed(3, "rime"), "rime"), [])
	check(other != marks, "Rime's landmarks copy Outhold's")
