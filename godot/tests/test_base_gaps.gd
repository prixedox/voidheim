extends TestCase
## Base-building loose ends: roof-top landing pads, pillars under upper floors over bare ground, outposts
## seated level on slopes, and Belt vaults that no longer vanish where a room would hang over the void.


func test_landing_pads_stand_on_any_storey() -> void:
	check(not Factory.GROUND_ONLY.has("landing_pad"), "a landing pad is still ground-only")
	var f := Factory.new()
	f.add_machine(Vector2i(3, 0), "landing_pad", 0, "", "", 1)
	f.add_machine(Vector2i(1, 0), "landing_pad", 0)
	var pads := f.pads()
	check(pads.size() == 2, "%d pads found" % pads.size())
	check(int(pads[0].level) == 0 and pads[0].cell == Vector2i(1, 0), "the ground's pad doesn't come first")
	check(int(pads[1].level) == 1 and pads[1].machine == f.machine_at(Vector2i(3, 0), 1), "the roof pad isn't the storey's machine")
	Logistics.deliver({"items": {"steel": 5}}, pads[1].machine)
	check(int(f.machine_at(Vector2i(3, 0), 1).output.get("steel", 0)) == 5, "cargo didn't land on the roof pad")


func test_upper_floors_over_bare_ground_stand_on_pillars() -> void:
	var base := Base.new()
	base.ground = func(_key: String) -> float: return 2.0
	check(base.pillar_drop("cell:0:0", 1.0) == 0.0, "a ground-storey floor got a pillar")
	var up := VoidBuild.at_level("cell:0:0", 1)
	check(absf(base.pillar_drop(up, 5.2) - 3.0) < 0.01, "pillar under a bare upper floor is %.2f m" % base.pillar_drop(up, 5.2))
	base.pieces["cell:0:0"] = {"kind": "floor", "y": 2.1}
	check(base.pillar_drop(up, 5.2) == 0.0, "a floor over a floor got a pillar")
	base.free()


func test_outposts_sit_level_over_a_slope() -> void:
	var slope := func(x: float, _z: float) -> float: return x * 0.5
	var hut := {"kind": "outpost", "x": 10.0, "z": 0.0, "yaw": 0.0}
	var seat := Points.seat(hut, slope)
	var far_edge := 10.0 + Points.OUTPOST_INSIDE.x + 0.3
	check(float(seat[0]) >= far_edge * 0.5, "the deck at %.2f is under the slope's top %.2f" % [seat[0], far_edge * 0.5])
	check(float(seat[1]) > 1.5, "no plinth under an outpost on a slope (%.2f)" % seat[1])
	var probe := Points.seat({"kind": "probe", "x": 10.0, "z": 0.0, "yaw": 0.0}, slope)
	check(float(probe[0]) < 5.0 and float(probe[1]) == 0.0, "a probe isn't sunk to its lowest ground")


func test_belt_vaults_keep_their_sound_rooms() -> void:
	for world_seed: int in [3, 7, 11, 19]:
		var gen := TerrainGen.new(world_seed, "shard_belt")
		for v: Dictionary in Vaults.of(gen, Landmarks.of(gen, [] as Array[Vector2])):
			var rooms: Array = v.rooms
			check(rooms.size() >= 2, "a Belt vault with %d rooms" % rooms.size())
			for i in rooms.size():
				var c := Vaults.room_centre(v, i)
				check(not gen.void_at(c.x, c.z), "a Belt vault room hangs over the void")
