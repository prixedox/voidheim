extends TestCase
## Holder vaults: under landmarks, rooms chained edge to edge deep below the ground above them, each
## holding a record, a fixed locker and vents on a beat.


func _vaults(body: String) -> Array[Dictionary]:
	var gen := TerrainGen.new(7, body)
	return Vaults.of(gen, Landmarks.of(gen, [] as Array[Vector2]))


func test_vaults_chain_rooms_deep_under_the_ground() -> void:
	var gen := TerrainGen.new(7, "outhold")
	var vs := _vaults("outhold")
	check(vs.size() >= 1 and vs.size() <= Vaults.PER_WORLD, "%d vaults on a world" % vs.size())
	check(_vaults("outhold") == vs, "vaults differ for the same seed")
	for v: Dictionary in vs:
		var rooms: Array = v.rooms
		check(rooms.size() >= Vaults.ROOMS_MIN and rooms.size() <= Vaults.ROOMS_MAX, "%d rooms" % rooms.size())
		check(rooms[0] == Vector2i.ZERO, "the entry room isn't under the hatch")
		for i in range(1, rooms.size()):
			check(absi(rooms[i].x - rooms[i - 1].x) + absi(rooms[i].y - rooms[i - 1].y) == 1, "rooms %d and %d don't touch" % [i - 1, i])
			check(rooms.count(rooms[i]) == 1, "a room is used twice")
		for i in rooms.size():
			var c := Vaults.room_centre(v, i)
			check(gen.height(c.x, c.z) - c.y >= Vaults.VAULT_DEPTH - 0.01, "a room is only %.1f m under the ground" % (gen.height(c.x, c.z) - c.y))
			check(Vaults.inside(v, c + Vector3(0, 1, 0)), "a room's middle isn't inside the vault")
		check(not Vaults.inside(v, Vector3(v.x, gen.height(v.x, v.z), v.z)), "the surface counts as inside")
		check(Vaults.inside(v, Vaults.locker(v) + Vector3(0, 1, 0)) and Vaults.inside(v, Vaults.terminal(v) + Vector3(0, 1, 0)) and Vaults.inside(v, Vaults.ladder(v) + Vector3(0, 1, 0)), "locker, terminal or ladder outside the rooms")
	check(vs[0].record == "v01", "the first vault doesn't hold the first record")


func test_records_loot_and_vents() -> void:
	var records: Array[String] = []
	for body: String in ["outhold", "cinder", "rime", "verdance", "shard_belt"]:
		check(HolderLogs.records_for(body).size() == 2, "%s has %d vault records" % [body, HolderLogs.records_for(body).size()])
		records.append_array(HolderLogs.records_for(body))
	check(records.size() == HolderLogs.RECORDS.size(), "a vault record belongs to no world")
	check(Vaults.loot("x:vault:0") == Vaults.loot("x:vault:0") and not Vaults.loot("x:vault:0").is_empty(), "locker loot not fixed")
	for id: String in Vaults.loot("x:vault:0"):
		check(Items.exists(id), "locker holds unknown %s" % id)
	var on := 0
	for t in 600:
		if Vaults.bursting("x:vault:0", 0, t * 0.1):
			on += 1
	check(absf(on / 600.0 - Vaults.BURST / Vaults.PERIOD) < 0.03, "a vent bursts %.2f of the time" % (on / 600.0))
	var s := SaveData.new()
	s.logs = PackedStringArray(["v03"])
	check(SaveData.parse(s.to_json()).data != null, "a save with a vault record didn't load")


## Every vault on every world is guarded, in its locker's room at least, by the world's own walkers that
## fight hand to hand, each standing inside a room past the entry, with an id that names its vault.
func test_vaults_are_guarded() -> void:
	for body: String in ["outhold", "cinder", "rime", "verdance", "shard_belt"]:
		var kinds := Creatures.vault_guards(body)
		check(not kinds.is_empty(), "nothing guards %s's vaults" % body)
		for kind in kinds:
			var d: Dictionary = Creatures.DEFS[kind]
			check(d.get("body", "outhold") == body and not d.get("boss", false) and not d.get("flies", false) and not d.get("burrower", false), "%s guards a vault on %s" % [kind, body])
		for v: Dictionary in _vaults(body):
			var guards: Array = v.guards
			check(not guards.is_empty(), "%s is unguarded" % v.id)
			var far := Vaults.room_centre(v, (v.rooms as Array).size() - 1)
			check(guards.any(func(g: Dictionary) -> bool: return Vector2(g.x - far.x, g.z - far.z).length() < 3.0), "%s's locker is unguarded" % v.id)
			for g: Dictionary in guards:
				var at := Vector3(g.x, float(v.floor) + 1.0, g.z)
				check(kinds.has(g.kind) and Vaults.inside(v, at) and Vector2(g.x - v.x, g.z - v.z).length() > Vaults.ROOM * 0.5, "%s stands wrong: %s" % [g.id, g])
				check((g.id as String).begins_with(v.id + ":guard:"), "guard id %s isn't its vault's" % g.id)
	check(_vaults("cinder") == _vaults("cinder"), "guards differ for the same seed")
