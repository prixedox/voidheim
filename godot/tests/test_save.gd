extends TestCase


func test_round_trip() -> void:
	var s := SaveData.new()
	s.world_seed = 1234
	s.player_position = Vector3(1.5, -2.25, 300.0)
	s.view_yaw = 0.7
	s.time = 4567.5
	s.health = 42.0
	s.inventory = {"iron_ore": 3, "ice": 1}
	var back: Dictionary = SaveData.parse(s.to_json())
	check(back.error == "", "error: %s" % back.error)
	var r := back.data as SaveData
	check(r.world_seed == 1234 and r.player_position == s.player_position and r.view_yaw == 0.7 and r.time == 4567.5, "round trip changed the save")
	check(r.health == 42.0 and r.inventory == {"iron_ore": 3, "ice": 1}, "round trip changed vitals or inventory: %s %s" % [r.health, r.inventory])


func test_rejects_bad_files() -> void:
	for bad: String in [
		"", "not json", "[]", '{"version": 99}',
		'{"version": 1, "seed": 1.5, "player": [0,0,0], "view_yaw": 0, "time": 0}',
		'{"version": 1, "seed": 1, "player": [0,0], "view_yaw": 0, "time": 0}',
		'{"version": 1, "seed": 1, "player": [0,"x",0], "view_yaw": 0, "time": 0}',
		'{"version": 1, "seed": 1, "player": [0,0,1e9], "view_yaw": 0, "time": 0}',
		'{"version": 1, "seed": 1, "player": [0,0,0], "view_yaw": "a", "time": 0}',
		'{"version": 1, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": -5}',
		'{"version": 1, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": 0, "vitals": [1,1], "inventory": {}}',
		'{"version": 1, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": 0, "vitals": [1,1,1], "inventory": {"gold": 1}}',
		'{"version": 1, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": 0, "vitals": [1,1,1], "inventory": {"ice": 0.5}, "mined": []}',
		'{"version": 1, "seed": 1, "player": [0,0,0], "view_yaw": 0, "time": 0, "vitals": [1,1,1], "inventory": {}, "mined": [3]}',
	]:
		var r: Dictionary = SaveData.parse(bad)
		check(r.data == null and r.error != "", "accepted bad save: %s" % bad)
