extends TestCase


func test_raids_are_fixed_by_seed_and_grow_with_bosses() -> void:
	var quiet := 0
	var raided := 0
	for day in range(2, 200):
		var r := Raids.for_night(42, day, "outhold", 0)
		check(r == Raids.for_night(42, day, "outhold", 0), "raid on day %d changed" % day)
		if r.is_empty():
			quiet += 1
		else:
			raided += 1
	check(raided > 30 and quiet > raided, "raids on %d of %d nights" % [raided, raided + quiet])
	check(Raids.for_night(42, 0, "outhold", 3).is_empty() and Raids.for_night(42, 1, "outhold", 3).is_empty(), "raid in the first nights")
	for day in range(2, 100):
		var weak := Raids.for_night(7, day, "cinder", 0)
		if not weak.is_empty():
			check(Raids.for_night(7, day, "cinder", 2).size() > weak.size(), "beating bosses didn't grow raids")
			check(weak.all(func(k: String) -> bool: return Creatures.DEFS[k].get("body", "outhold") == "cinder"), "Cinder raided by another world's creatures: %s" % [weak])
			return
	check(false, "no raid found on Cinder")


func test_wrecks_hold_every_log_once() -> void:
	var found := {}
	for body: String in ["outhold", "cinder", "rime"]:
		var gen := TerrainGen.new(SolarSystem.body_seed(9, body), body)
		var ws := Wrecks.of(gen)
		check(ws.size() == Wrecks.PER_WORLD, "%s has %d wrecks" % [body, ws.size()])
		check(ws == Wrecks.of(gen), "%s wrecks moved" % body)
		for w: Dictionary in ws:
			check(Vector2(w.x, w.z).length() < TerrainGen.RADIUS, "wreck off the world")
			if w.log != "":
				found[w.log] = int(found.get(w.log, 0)) + 1
	check(found.size() == HolderLogs.LOGS.size() and found.values().all(func(n: int) -> bool: return n == 1), "logs placed: %s" % [found])


func test_salvage_is_fixed_and_real() -> void:
	var a := Wrecks.salvage("outhold:wreck:2")
	check(a == Wrecks.salvage("outhold:wreck:2"), "salvage changed")
	for item: String in a:
		check(Items.exists(item), "salvage gives unknown %s" % item)
