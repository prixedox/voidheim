extends TestCase


func test_the_chance_is_low_and_grows_dry() -> void:
	check(Finds.chance(0) == Finds.CHANCE and Finds.CHANCE <= 0.25, "the first trip's chance: %.2f" % Finds.chance(0))
	check(Finds.chance(2) > Finds.chance(1) and Finds.chance(1) > Finds.chance(0), "dry trips don't raise it")
	check(Finds.chance(100) == Finds.MOST and Finds.MOST < 1.0, "it is never sure")


func test_finds_come_now_and_then() -> void:
	var hits := 0
	var dry := 0
	var longest := 0
	var kinds := {}
	for trip in 400:
		var f := Finds.roll(777, trip, dry)
		if f.is_empty():
			dry += 1
			longest = maxi(longest, dry)
			continue
		hits += 1
		dry = 0
		kinds[f.kind] = true
		check(f.dist >= Finds.NEAREST and f.dist <= Finds.FARTHEST and absf(f.angle) <= Finds.SPREAD, "a find out of place: %s" % [f])
	check(hits > 400 * 0.2 and hits < 400 * 0.6, "%d finds in 400 trips" % hits)
	check(longest <= 12, "%d trips in a row with nothing" % longest)
	check(kinds.size() == Finds.KINDS.size(), "kinds never found: %s" % [kinds.keys()])
	check(Finds.roll(777, 5, 0) == Finds.roll(777, 5, 0), "a trip's roll isn't the seed's")


func test_a_find_lies_ahead_and_holds_something() -> void:
	var at := Finds.place(Vector2(10, 10), Vector2(0, -1), {"angle": 0.0, "dist": 100.0})
	check(at.distance_to(Vector2(10, -90)) < 0.01, "not straight ahead: %s" % at)
	for kind: String in Finds.KINDS:
		var got := Finds.loot(kind, 3)
		check(not got.is_empty(), "%s holds nothing" % kind)
		for item: String in got:
			check(Items.DEFS.has(item), "%s holds an unknown %s" % [kind, item])
