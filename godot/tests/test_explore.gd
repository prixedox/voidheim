extends TestCase


func test_reveal_marks_around_you() -> void:
	var g := Explore.blank()
	check(Explore.reveal(g, 100, -200, Explore.SIGHT), "nothing revealed")
	check(Explore.seen(g, 100, -200) and Explore.seen(g, 150, -200), "near cells not seen")
	check(not Explore.seen(g, 600, 600), "far cell seen")
	check(not Explore.reveal(g, 100, -200, Explore.SIGHT), "revealed the same place twice")


func test_encode_round_trip_and_rejects_junk() -> void:
	var g := Explore.blank()
	Explore.reveal(g, -900, 400, 200)
	check(Explore.decode(Explore.encode(g)) == g, "grid changed in a save")
	check(Explore.encode(g).length() < 2000, "map save too big")
	check(Explore.decode("bm90IGEgbWFw") == null, "accepted a wrong-sized map")


func test_world_corners_fit_the_grid() -> void:
	for p: Vector2 in [Vector2(-TerrainGen.RADIUS, -TerrainGen.RADIUS), Vector2(TerrainGen.RADIUS - 1, TerrainGen.RADIUS - 1)]:
		var c := Explore.cell_of(p.x, p.y)
		check(c.x >= 0 and c.y >= 0 and c.x < Explore.SIDE and c.y < Explore.SIDE, "corner %s off the grid: %s" % [p, c])
