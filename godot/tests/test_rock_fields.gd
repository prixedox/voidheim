extends TestCase


func _gen() -> TerrainGen:
	return TerrainGen.new(SolarSystem.body_seed(777, "outhold"), "outhold")


func test_boulder_fields_are_seeded_per_square() -> void:
	var gen := _gen()
	var none: Array[Vector3] = []
	var fields := 0
	var stones := 0
	for i in range(-6, 6):
		for j in range(-6, 6):
			var a := RockFields.boulders(gen, Vector2i(i, j), none)
			check(a == RockFields.boulders(gen, Vector2i(i, j), none), "square %d,%d came out differently twice" % [i, j])
			if not a.is_empty():
				fields += 1
				stones += a.size()
				check(a.size() <= 30, "a field of %d stones" % a.size())
	check(fields > 20 and fields < 90, "%d of 144 squares hold boulder fields" % fields)
	check(stones > fields * 8, "%d stones in %d fields" % [stones, fields])
	var other := TerrainGen.new(SolarSystem.body_seed(778, "outhold"), "outhold")
	var same := 0
	for i in range(-6, 6):
		if RockFields.boulders(gen, Vector2i(i, 3), none) == RockFields.boulders(other, Vector2i(i, 3), none):
			same += 1
	check(same < 12, "another seed laid the same boulders")


func test_boulders_keep_clear() -> void:
	var gen := _gen()
	var spot := Vector3(400.0, -300.0, 25.0)
	var keep: Array[Vector3] = [spot]
	for i in range(-6, 6):
		for j in range(-6, 6):
			for b: Dictionary in RockFields.boulders(gen, Vector2i(i, j), keep):
				var at := Vector2(b.x, b.z)
				check(at.length() >= RockFields.CLEAR, "a boulder %.0f m from the landing site" % at.length())
				check(at.distance_to(Vector2(spot.x, spot.y)) >= spot.z, "a boulder inside a kept-clear spot")
				check(float(b.size) >= 0.5 and float(b.size) <= 3.0, "a boulder %.1f m big" % b.size)


func test_cliff_rock_clads_steep_ground_and_thins_out_round_it() -> void:
	var gen := _gen()
	var clad := 0
	for i in range(-8, 8):
		for j in range(-8, 8):
			var sq := Vector2i(i, j)
			var cells := RockFields.cliff_cells(gen, sq)
			check(cells == RockFields.cliff_cells(gen, sq), "square %d,%d clad differently twice" % [i, j])
			var n := int(RockFields.SQUARE / RockFields.CLIFF_STEP)
			for a in n:
				for b in n:
					var c := sq * n + Vector2i(a, b)
					var at := (Vector2(c) + Vector2(0.5, 0.5)) * RockFields.CLIFF_STEP
					if RockFields.slope_at(gen, at.x, at.y).length() > RockFields.CLIFF_SLOPE and at.length() < TerrainGen.RADIUS - 20.0:
						check(cells.has(c), "steep cell %s left bare" % c)
			clad += cells.size()
	check(clad > 20, "only %d cells clad in rock across 256 squares" % clad)


func test_cliff_rock_stands_out_on_steep_ground_and_sinks_on_gentle() -> void:
	var gen := _gen()
	var steep := Vector2i.MAX
	for i in range(-20, 20):
		for j in range(-20, 20):
			var at := (Vector2(i, j) + Vector2(0.5, 0.5)) * RockFields.CLIFF_STEP
			if steep == Vector2i.MAX and RockFields.slope_at(gen, at.x, at.y).length() > RockFields.CLIFF_SLOPE + 0.2:
				steep = Vector2i(i, j)
	check(steep != Vector2i.MAX, "no steep cell to test on")
	var cells: Array[Vector2i] = [steep]
	var mesh := RockFields.cliff_mesh(gen, cells)
	var g := RockFields.CLIFF_GRID + 1
	check((mesh.verts as PackedVector3Array).size() == g * g and (mesh.indices as PackedInt32Array).size() == RockFields.CLIFF_GRID * RockFields.CLIFF_GRID * 6, "wrong grid size")
	var out := 0
	for v: Vector3 in mesh.verts:
		var lift := v.y - gen.height(v.x, v.z)
		check(lift > -1.0 and lift < 2.5, "rock %.2f m off the ground" % lift)
		if lift > 0.15:
			out += 1
	check(out > g * g / 2, "only %d of %d points stand out of a steep cell" % [out, g * g])
	for n: Vector3 in mesh.normals:
		check(n.y > 0.0 and is_equal_approx(n.length(), 1.0), "a rock normal points down or isn't unit: %s" % n)
	var flat: Array[Vector2i] = [Vector2i(0, 0)]
	var low := RockFields.cliff_mesh(gen, flat)
	for v: Vector3 in low.verts:
		check(v.y < gen.height(v.x, v.z) + 0.05, "rock stands out of the flat landing site")
