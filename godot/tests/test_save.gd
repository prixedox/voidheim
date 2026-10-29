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
		'{"version": 2, "seed": 1.5, "player": [0,0,0], "view_yaw": 0, "time": 0}',
		'{"version": 2, "seed": 1, "player": [0,0], "view_yaw": 0, "time": 0}',
		'{"version": 2, "seed": 1, "player": [0,"x",0], "view_yaw": 0, "time": 0}',
		'{"version": 2, "seed": 1, "player": [0,0,1e9], "view_yaw": 0, "time": 0}',
		'{"version": 2, "seed": 1, "player": [0,0,0], "view_yaw": "a", "time": 0}',
		'{"version": 2, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": -5}',
		'{"version": 2, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": 0, "vitals": [1,1], "inventory": {}}',
		'{"version": 2, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": 0, "vitals": [1,1,1], "inventory": {"gold": 1}}',
		'{"version": 2, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": 0, "vitals": [1,1,1], "inventory": {"ice": 0.5}, "mined": []}',
		'{"version": 2, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": 0, "vitals": [1,1,1], "inventory": {}, "mined": [3]}',
		'{"version": 2, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": 0, "vitals": [1,1,1], "inventory": {}, "mined": [], "stations": [{"kind": "castle", "x": 0, "z": 0, "yaw": 0}]}',
	]:
		var r: Dictionary = SaveData.parse(bad)
		check(r.data == null and r.error != "", "accepted bad save: %s" % bad)


func test_version_one_saves_migrate() -> void:
	var r: Dictionary = SaveData.parse('{"version": 1, "seed": 9, "player": [4,0,5], "view_yaw": 0.5, "time": 100}')
	check(r.error == "", "v1 save rejected: %s" % r.error)
	var s := r.data as SaveData
	check(s.world_seed == 9 and s.player_position == Vector3(4, 0, 5), "v1 world or place lost")
	check(s.inventory == {"hand_drill": 1} and s.stations.is_empty() and s.health == 100.0, "v1 save not given a fresh start")
