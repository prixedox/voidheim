extends TestCase

## Saves written by the game's own code at earlier releases (tests/saves/README.md says how), each with
## the items, chests and bosses of its time.
const SAVES := ["res://tests/saves/8.1.0.save", "res://tests/saves/9-mid.save"]


## Every old save loads into today's game with its world intact, and saves again as today's format.
func test_old_saves_load() -> void:
	for path: String in SAVES:
		var r: Dictionary = SaveData.parse(FileAccess.get_file_as_string(path))
		check(r.data != null, "%s refused: %s" % [path, r.error])
		if r.data == null:
			continue
		var s := r.data as SaveData
		check(s.world_seed == 777 and is_equal_approx(s.time, 5000.0), "%s: seed or time lost" % path)
		check(s.inventory.get("iron_ore") == 6 and s.inventory.get("trophy_crawler") == 2, "%s: pack lost items: %s" % [path, s.inventory])
		check(s.pieces.has("fac:20:20") and s.pieces["fac:20:20"].kind == "chest" and s.pieces.has("fac:21:20"), "%s: base pieces lost: %s" % [path, s.pieces.keys()])
		check((s.factory_items.get("fac:20:20", {}) as Dictionary).get("output", {}).get("iron_ingot") == 3, "%s: the chest's contents were lost" % path)
		check(s.caches.size() == 1 and s.caches[0].items.get("stone") == 4, "%s: the dropped pack was lost: %s" % [path, s.caches])
		check(Array(s.defeated) == ["queen"] and s.stations.size() == 1, "%s: bosses or stations lost" % path)
		var again: Dictionary = SaveData.parse(s.to_json())
		check(again.data != null, "%s loaded but won't save and load again: %s" % [path, again.error])
