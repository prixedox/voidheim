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


func test_a_save_from_before_landings_has_landed_where_it_has_been() -> void:
	# v14 N3: no opening replays over a world already under way.
	var s := SaveData.new()
	s.body = "cinder"
	s.worlds["outhold"] = SaveData.new()
	var d: Dictionary = JSON.parse_string(s.to_json())
	d.erase("landed")
	var r := SaveData.parse(JSON.stringify(d))
	check(r.data != null, "an old save without landed refused: %s" % r.error)
	if r.data == null:
		return
	var back := r.data as SaveData
	check(back.landed.has("outhold") and back.landed.has("cinder"), "an old save landed on %s" % back.landed)
	d["opened"] = false
	d["worlds"] = {}
	d["body"] = "outhold"
	back = SaveData.parse(JSON.stringify(d)).data
	check(back != null and not back.landed.has("outhold"), "an old save whose opening never played has landed on %s" % (back.landed if back else "nothing"))
