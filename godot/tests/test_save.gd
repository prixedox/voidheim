extends TestCase


func test_round_trip() -> void:
	var s := SaveData.new()
	s.world_seed = 1234
	s.player_position = Vector3(1.5, -2.25, 300.0)
	s.view_yaw = 0.7
	s.time = 4567.5
	s.health = 42.0
	s.inventory = {"iron_ore": 3, "ice": 1}
	s.stations = [{"kind": "smelter", "x": 3.0, "z": -4.0, "yaw": 1.0}]
	var back: Dictionary = SaveData.parse(s.to_json())
	check(back.error == "", "error: %s" % back.error)
	var r := back.data as SaveData
	check(r.world_seed == 1234 and r.player_position == s.player_position and r.view_yaw == 0.7 and r.time == 4567.5, "round trip changed the save")
	check(r.health == 42.0 and r.inventory == {"iron_ore": 3, "ice": 1}, "round trip changed vitals or inventory: %s %s" % [r.health, r.inventory])
	check(r.stations == s.stations, "round trip changed stations: %s" % [r.stations])


func test_rejects_bad_files() -> void:
	for bad: String in [
		"", "not json", "[]", '{"version": 99}', '{"version": 1, "seed": 1.5, "player": [0,0,0], "view_yaw": 0, "time": 0}',
		'{"version": 3, "seed": 1.5, "player": [0,0,0], "view_yaw": 0, "time": 0}',
		'{"version": 3, "seed": 1, "player": [0,0], "view_yaw": 0, "time": 0}',
		'{"version": 3, "seed": 1, "player": [0,"x",0], "view_yaw": 0, "time": 0}',
		'{"version": 3, "seed": 1, "player": [0,0,1e9], "view_yaw": 0, "time": 0}',
		'{"version": 3, "seed": 1, "player": [0,0,0], "view_yaw": "a", "time": 0}',
		'{"version": 3, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": -5}',
		'{"version": 3, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": 0, "vitals": [1,1], "inventory": {}}',
		'{"version": 3, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": 0, "vitals": [1,1,1], "inventory": {"gold": 1}}',
		'{"version": 3, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": 0, "vitals": [1,1,1], "inventory": {"ice": 0.5}, "mined": []}',
		'{"version": 3, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": 0, "vitals": [1,1,1], "inventory": {}, "mined": [3]}',
		'{"version": 3, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": 0, "vitals": [1,1,1], "inventory": {}, "mined": [], "stations": [{"kind": "castle", "x": 0, "z": 0, "yaw": 0}]}',
	]:
		var r: Dictionary = SaveData.parse(bad)
		check(r.data == null and r.error != "", "accepted bad save: %s" % bad)


func test_version_one_saves_migrate() -> void:
	var r: Dictionary = SaveData.parse('{"version": 1, "seed": 9, "player": [4,0,5], "view_yaw": 0.5, "time": 100}')
	check(r.error == "", "v1 save rejected: %s" % r.error)
	var s := r.data as SaveData
	check(s.world_seed == 9 and s.player_position == Vector3(4, 0, 5), "v1 world or place lost")
	check(s.inventory == {"hand_drill": 1} and s.stations.is_empty() and s.health == 100.0, "v1 save not given a fresh start")


func test_ships_round_trip_and_reject_bad_blocks() -> void:
	var s := SaveData.new()
	s.world_seed = 1
	var t := Transform3D(Basis(Vector3.UP, 0.5), Vector3(10, 4, -3))
	s.ships = [{"transform": t, "blocks": [[0, 0, 0, "cockpit", 0], [0, -1, 0, "ion_thruster", 3]], "wear": [[0, -1, 0, 35.5]]}]
	var r: Dictionary = SaveData.parse(s.to_json())
	check(r.error == "", "ship save rejected: %s" % r.error)
	var back := (r.data as SaveData).ships
	check(back.size() == 1 and (back[0].transform as Transform3D).is_equal_approx(t) and back[0].blocks == s.ships[0].blocks, "ship changed: %s" % [back])
	check(back[0].wear == s.ships[0].wear, "block damage lost in a save: %s" % [back[0].wear])
	check(back[0].hold == {}, "a ship saved without a hold didn't load empty: %s" % [back[0].hold])
	check(back[0].large == false, "an old ship loaded on the large grid")
	s.ships[0]["large"] = true
	check((SaveData.parse(s.to_json()).data as SaveData).ships[0].large == true, "the large grid lost in a save")
	s.ships[0].erase("large")
	check(back[0].builder == 0, "an old ship loaded with a builder: %s" % [back[0].builder])
	s.ships[0]["builder"] = 2147000123
	check((SaveData.parse(s.to_json()).data as SaveData).ships[0].builder == 2147000123, "the ship's builder lost in a save")
	check(SaveData.parse(s.to_json().replace("2147000123", "-5")).data == null, "accepted a negative builder")
	check(SaveData.parse(s.to_json().replace("2147000123", "0.5")).data == null, "accepted a fractional builder")
	s.ships[0].erase("builder")
	s.ships[0]["hold"] = {"iron_ore": 12}
	var held: Dictionary = (SaveData.parse(s.to_json()).data as SaveData).ships[0].hold
	check(held == {"iron_ore": 12}, "ship hold lost in a save: %s" % [held])
	check(SaveData.parse(s.to_json().replace('"iron_ore"', '"moon_cheese"')).data == null, "accepted an unknown item in a ship hold")
	check(SaveData.parse(s.to_json().replace("35.5", "-1")).data == null, "accepted negative block damage")
	var bad := s.to_json().replace('"ion_thruster"', '"warp_drive"')
	check(SaveData.parse(bad).data == null, "accepted an unknown ship block")


func test_battery_charge_survives_a_save() -> void:
	var s := SaveData.new()
	s.battery = 1234.5
	check((SaveData.parse(s.to_json()).data as SaveData).battery == 1234.5, "battery charge lost in a save")


func test_room_air_is_kept_and_old_saves_load_it_full() -> void:
	var s := SaveData.new()
	s.room_air = 37.0
	check((SaveData.parse(s.to_json()).data as SaveData).room_air == 37.0, "the rooms' air lost in a save")
	var old: Dictionary = JSON.parse_string(s.to_json())
	old.erase("room_air")
	check((SaveData.parse(JSON.stringify(old)).data as SaveData).room_air == LifeSupport.ROOM_AIR, "a save without room air didn't load it full")
	old["room_air"] = LifeSupport.ROOM_AIR + 1.0
	check(SaveData.parse(JSON.stringify(old)).data == null, "room air over full loaded")
	s.switch_to("cinder", 10.0)
	check(s.room_air == LifeSupport.ROOM_AIR, "Cinder's rooms started with the dead moon's air: %s" % s.room_air)
	s.switch_to("outhold", 20.0)
	check(s.room_air == 37.0, "the dead moon's rooms lost their air on a trip: %s" % s.room_air)


## Every field set away from its default comes back unchanged: catches a field written but never read.
## Dropped packs are shared world: each keeps its id and its owner's key; older saves have neither (0).
func test_dropped_packs_keep_id_and_owner() -> void:
	var s := SaveData.new()
	s.caches = [{"x": 1.0, "z": 2.0, "items": {"stone": 4}, "id": 7, "owner": 2147000123}]
	var back := (SaveData.parse(s.to_json()).data as SaveData).caches
	check(back.size() == 1 and back[0].id == 7 and back[0].owner == 2147000123 and back[0].items == {"stone": 4}, "a pack changed in a save: %s" % [back])
	check(SaveData.parse(s.to_json().replace("2147000123", "-5")).data == null, "accepted a negative pack owner")
	check(SaveData.parse(s.to_json().replace("2147000123", "0.5")).data == null, "accepted a fractional pack owner")
	s.caches = [{"x": 1.0, "z": 2.0, "items": {"stone": 4}}]
	back = (SaveData.parse(s.to_json()).data as SaveData).caches
	check(back[0].id == 0 and back[0].owner == 0, "an old pack loaded with an id or owner: %s" % [back])


func test_every_field_round_trips() -> void:
	var s := SaveData.new()
	s.world_seed = 77
	s.player_position = Vector3(1, 2, 3)
	s.view_yaw = 0.25
	s.time = 900.0
	s.health = 50.0
	s.stamina = 60.0
	s.oxygen = 70.0
	s.inventory = {"stone": 3}
	s.mined = PackedStringArray(["1:2:0"])
	s.stations = [{"kind": "smelter", "x": 1.0, "z": 2.0, "yaw": 0.5}]
	s.caches = [{"x": 4.0, "z": 5.0, "items": {"ice": 2}, "id": 3, "owner": 2222}]
	s.defeated = PackedStringArray(["queen"])
	s.meals = {"ration": 120.0, "fish_fillet": 30.0}
	s.pieces = {"cell:0:0": {"kind": "floor", "y": 1.0}, "fac:2:0": {"kind": "chest", "y": 1.0, "dir": 1}, "device:3:3": {"kind": "vegetube", "y": 1.0, "since": 50.0}, "fac:4:0": {"kind": "landing_pad", "y": 1.0, "dir": 0, "dest": "rime", "filter": "steel"}}
	s.planet = {"heat": 10.0, "pressure": 20.0}
	s.factory_items = {"fac:2:0": {"input": {"stone": 1}, "output": {}, "belt": []}}
	s.battery = 99.0
	s.room_air = 42.5
	s.ships = [{"transform": Transform3D(Basis(), Vector3(9, 9, 9)), "blocks": [[0, 0, 0, "cockpit", 0]], "h2": 250.0}]
	s.difficulty = "ironman"
	s.breach = 2
	s.trauma = {"stacks": 2, "left": 140.0}
	s.condition = {"iron_blade": 0.2}
	s.heat = 40.0
	s.told = PackedStringArray(["dodge", "cold_rime"])
	s.kept_since = 3600.0
	var r: Dictionary = SaveData.parse(s.to_json())
	check(r.error == "", "full save rejected: %s" % r.error)
	if r.data == null:
		return
	var b := r.data as SaveData
	for field: String in ["world_seed", "player_position", "view_yaw", "time", "health", "stamina", "oxygen", "inventory", "mined", "stations", "caches", "defeated", "meals", "pieces", "planet", "factory_items", "battery", "room_air", "goal", "difficulty", "trauma", "breach", "condition", "heat", "told", "kept_since"]:
		check(JSON.stringify(b.get(field), "", true) == JSON.stringify(s.get(field), "", true), "%s changed: %s → %s" % [field, s.get(field), b.get(field)])
	check(b.ships.size() == 1 and b.ships[0].blocks == s.ships[0].blocks and b.ships[0].h2 == 250.0, "ships changed: %s" % [b.ships])
	check(b.ships[0].tank == Expedition.ROVER_TANK, "a ship saved without air didn't load with a full tank: %s" % [b.ships[0]])
	s.ships[0].blocks.append([1, 0, 0, "oxygen_tank", 0])
	s.ships[0].tank = Expedition.ROVER_TANK + 50.0
	check(SaveData.parse(s.to_json()).data != null, "a ship with an oxygen tank couldn't save more air than a rover holds")
	s.ships[0].blocks.pop_back()
	check(SaveData.parse(s.to_json()).data == null, "accepted more air than the ship's tanks hold")
	s.ships[0].tank = 37.5
	var again: Dictionary = SaveData.parse(s.to_json())
	check(again.data != null and (again.data as SaveData).ships[0].tank == 37.5, "rover air lost in a save: %s" % [again])
	s.ships[0].tank = -1.0
	check(SaveData.parse(s.to_json()).data == null, "a tank below empty loaded")
	s.ships[0].tank = 37.5
	s.told = PackedStringArray(["no_such_hint"])
	check(SaveData.parse(s.to_json()).data == null, "a save with an unknown hint loaded")


func test_travel_keeps_each_world() -> void:
	var s := SaveData.new()
	s.world_seed = 5
	s.inventory = {"stone": 9}
	s.pieces = {"cell:0:0": {"kind": "floor", "y": 1.0}}
	s.planet = {"heat": 500.0}
	s.switch_to("cinder", 1000.0)
	check(s.body == "cinder" and s.pieces.is_empty() and s.planet.is_empty(), "Cinder didn't start fresh: %s %s" % [s.pieces, s.planet])
	check(s.inventory == {"stone": 9}, "your pack didn't come along")
	s.pieces = {"cell:5:5": {"kind": "floor", "y": 2.0}}
	var back: Dictionary = SaveData.parse(s.to_json())
	check(back.error == "", "two-world save rejected: %s" % back.error)
	var r := back.data as SaveData
	r.switch_to("outhold", 2000.0)
	check(r.pieces.has("cell:0:0") and float(r.planet.heat) == 500.0 and r.left_at == 1000.0, "Outhold's world lost on the way: %s %s %s" % [r.pieces, r.planet, r.left_at])
	check((r.worlds.cinder as SaveData).pieces.has("cell:5:5"), "Cinder's world lost")


func test_version_two_saves_migrate() -> void:
	var s := SaveData.new()
	var d := s.to_dict()
	d.version = 2.0
	d.erase("body")
	d.erase("worlds")
	d.erase("left_at")
	var r := SaveData.from_dict(JSON.parse_string(JSON.stringify(d)), false)
	check(r.error == "" and (r.data as SaveData).body == "outhold", "v2 save: %s" % r.error)


func test_settings_parse_and_round_trip() -> void:
	var r := VoidSettings.parse("quality=high\nsensitivity=1.5\nvolume=0.3\n")
	check(r.settings.quality == "high" and r.settings.sensitivity == 1.5 and r.settings.volume == 0.3 and r.errors.is_empty(), "parse: %s" % [r])
	check(VoidSettings.parse(VoidSettings.format(r.settings)).settings == r.settings, "round trip changed settings")
	check(VoidSettings.parse("low").settings.quality == "low", "old one-word settings file not read")
	var bad := VoidSettings.parse("quality=ultra\nsensitivity=99\nfov=200")
	check(bad.settings == VoidSettings.DEFAULTS and bad.errors.size() == 3, "bad values: %s" % [bad])


func test_a_character_goes_home_without_the_world() -> void:
	var home := SaveData.new()
	home.world_seed = 5
	home.pieces = {"cell:0:0": {"kind": "floor", "y": 1.0}}
	var away := SaveData.new()
	away.world_seed = 9
	away.inventory = {"cobalt_suit": 1}
	away.meals = {"ration": 100.0}
	away.goal = 4
	away.logs = PackedStringArray(["h01"])
	home.carry_character(away)
	check(home.inventory == away.inventory and home.meals == away.meals and home.goal == 4 and home.logs == away.logs, "character not carried: %s %s %s" % [home.inventory, home.goal, home.logs])
	check(home.world_seed == 5 and home.pieces.has("cell:0:0"), "the world came along with the character")
	away.inventory["stone"] = 1
	check(not home.inventory.has("stone"), "the carried pack is still shared with the other save")
	for f in SaveData.CHARACTER_FIELDS:
		check(not SaveData.WORLD_FIELDS.has(f), "%s is both yours and the world's" % f)


func test_saves_from_before_difficulty_are_frontier() -> void:
	var d: Dictionary = JSON.parse_string(SaveData.new().to_json())
	d.erase("difficulty")
	d.erase("trauma")
	d.erase("condition")
	var r := SaveData.from_dict(d, false)
	check(r.error == "" and (r.data as SaveData).difficulty == "frontier" and (r.data as SaveData).trauma == Hardship.none(), "old save read as %s" % [r])
	check((SaveData.from_dict(d, false).data as SaveData).condition == {}, "old save's gear isn't whole")
	d["condition"] = {"iron_blade": 2.0}
	check(SaveData.from_dict(d, false).data == null, "accepted a blade in better than new condition")
	d.erase("condition")
	d["difficulty"] = "nightmare"
	check(SaveData.from_dict(d, false).data == null, "accepted an unknown difficulty")
