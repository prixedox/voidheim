extends TestCase


func _gen(seed: int) -> TerrainGen:
	return TerrainGen.new(seed)


func test_points_are_spread_about_one_per_cell_and_fixed_by_the_seed() -> void:
	var gen := _gen(7)
	var points := Points.of(gen, [])
	var again := Points.of(gen, [])
	check(points == again, "the same seed laid out different points")
	check(points != Points.of(_gen(8), []), "another seed laid out the same points")
	# One per 150 m square at most, four in five kept, within the world's disc.
	var squares := PI * pow(TerrainGen.RADIUS - 60.0, 2.0) / (Points.CELL * Points.CELL)
	check(points.size() > squares * 0.6 and points.size() < squares * 0.95, "%d points over %d squares" % [points.size(), int(squares)])
	var ids := {}
	for p in points:
		ids[p.id] = true
		check(Vector2(p.x, p.z).length() >= Points.CLEAR, "a point on the landing site")
		check(Points.KINDS.has(p.kind), "unknown kind %s" % p.kind)
	check(ids.size() == points.size(), "two points share an id")
	var closest := INF
	for a in points.size():
		for b in range(a + 1, mini(points.size(), a + 40)):
			closest = minf(closest, Vector2(points[a].x, points[a].z).distance_to(Vector2(points[b].x, points[b].z)))
	check(closest >= Points.CELL * 0.4 - 0.01, "two points only %.0f m apart" % closest)


func test_points_keep_clear_of_what_they_are_told_to() -> void:
	var gen := _gen(7)
	var p: Dictionary = Points.of(gen, [])[10]
	var moved := Points.of(gen, [Vector3(p.x, p.z, 30.0)])
	check(not moved.any(func(q: Dictionary) -> bool: return q.id == p.id), "a point stayed inside ground kept clear")


func test_every_kind_holds_real_loot_fixed_per_point() -> void:
	for kind: String in Points.KINDS:
		var a := Points.loot("x:point:1:2", kind)
		check(not a.is_empty(), "%s held nothing" % kind)
		check(a == Points.loot("x:point:1:2", kind), "%s loot changed between searches" % kind)
		for item: String in Points.LOOT[kind]:
			check(Items.exists(item), "%s holds unknown %s" % [kind, item])


## Every field note of a world sits at one of its probes or beacons, for any seed, each at most once, and
## the nearest holder has the first note.
func test_every_field_note_can_be_found() -> void:
	for seed: int in [3, 11, 42]:
		for body: String in ["outhold", "cinder", "rime", "verdance", "shard_belt"]:
			var gen := TerrainGen.new(seed, body)
			var pts := Points.of(gen, [])
			var held := pts.filter(func(p: Dictionary) -> bool: return p.note != "")
			var ids := held.map(func(p: Dictionary) -> String: return p.note)
			for id: String in HolderLogs.notes_for(body):
				check(ids.count(id) == 1, "seed %d %s: note %s is held %d times" % [seed, body, id, ids.count(id)])
			check(held.all(func(p: Dictionary) -> bool: return p.kind in ["probe", "beacon"]), "a note at something other than a probe or beacon")
			var nearest: Dictionary = held[0]
			for p: Dictionary in held:
				if Vector2(p.x, p.z).length() < Vector2(nearest.x, nearest.z).length():
					nearest = p
			check(nearest.note == HolderLogs.notes_for(body)[0], "seed %d %s: the nearest note is %s" % [seed, body, nearest.note])


func test_new_kinds_turn_up_with_shapes_and_weights() -> void:
	var total := 0.0
	for kind: String in Points.KINDS:
		total += float(Points.KINDS[kind][0])
		check(PointOfInterest.SHAPES.has(kind) and Points.LOOT.has(kind), "%s has no shape or loot" % kind)
	check(is_equal_approx(total, 1.0), "point weights add to %.2f" % total)
	var gen := TerrainGen.new(7, "outhold")
	var kinds := {}
	for p: Dictionary in Points.of(gen, [] as Array[Vector3]):
		kinds[p.kind] = true
	for kind: String in ["supply_drop", "survey_tower", "outpost"]:
		check(kinds.has(kind), "no %s on a world" % kind)


## An outpost is searched from inside its shelter, whichever way it faces; not from beside its walls,
## though they are within the other points' reach. The other kinds are searched within REACH.
func test_outposts_are_searched_from_inside() -> void:
	for yaw: float in [0.0, 0.6, PI / 2.0, 2.5]:
		var p := {"kind": "outpost", "x": 100.0, "z": -40.0, "yaw": yaw}
		var to_world := func(lx: float, lz: float) -> Vector3: return Vector3(lx, 0, lz).rotated(Vector3.UP, yaw) + Vector3(100.0, 0, -40.0)
		check(Points.can_search(p, to_world.call(-1.0, -0.4)), "can't search at the locker (yaw %s)" % yaw)
		check(Points.can_search(p, to_world.call(0.6, 1.1)), "can't search just in the doorway (yaw %s)" % yaw)
		check(not Points.can_search(p, to_world.call(0.6, 2.2), 1.5), "searched from outside the door (yaw %s)" % yaw)
		check(not Points.can_search(p, to_world.call(-2.3, -0.9), 1.5), "searched through the left wall (yaw %s)" % yaw)
	var cache := {"kind": "supply_cache", "x": 0.0, "z": 0.0, "yaw": 1.0}
	check(Points.can_search(cache, Vector3(3.0, 0, 0)) and not Points.can_search(cache, Vector3(4.0, 0, 0)), "a cache's reach isn't REACH")
	check(Points.can_search(cache, Vector3(4.0, 0, 0), 1.5), "slack doesn't widen the reach")
