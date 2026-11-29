extends TestCase


func test_wrecks_hold_every_log_once() -> void:
	var found := {}
	for body: String in ["outhold", "cinder", "rime", "verdance", "shard_belt"]:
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
