extends TestCase


func test_the_pod_carries_one_generator() -> void:
	var one := LifeSupport.demand({"o2_generator": 1})
	check(one <= LifeSupport.POD_POWER and LifeSupport.from_grid(one) == 0.0, "one generator needs the grid")
	var s := LifeSupport.split(one, 0.0, 30.0, 0.0)
	check(s.life == 1.0 and s.other == 0.0, "no grid, one generator: %s" % [s])
	var big := LifeSupport.demand({"o2_generator": 2, "o2_relay": 2})
	check(big == 16.0 and LifeSupport.from_grid(big) == 10.0, "a bigger base draws %s" % big)
	check(LifeSupport.split(big, 10.0, 0.0, 0.0).life == LifeSupport.POD_POWER / big, "a dark grid leaves only the pod")


func test_life_support_is_powered_before_machines() -> void:
	var s := LifeSupport.split(16.0, 10.0, 40.0, 10.0)
	check(s.life == 1.0 and s.other == 0.0, "10 kW went to the machines first: %s" % [s])
	s = LifeSupport.split(16.0, 10.0, 40.0, 30.0)
	check(s.life == 1.0 and is_equal_approx(s.other, 0.5), "the rest goes to the machines: %s" % [s])
	check(LifeSupport.split(0.0, 0.0, 0.0, 0.0) == {"life": 1.0, "other": 1.0}, "nothing built still fails")


func test_room_air_runs_down_and_comes_back() -> void:
	var r := LifeSupport.ROOM_AIR
	check(is_equal_approx(LifeSupport.seconds_left(r, 0.0), 180.0), "unpowered air lasts %s" % LifeSupport.seconds_left(r, 0.0))
	check(LifeSupport.seconds_left(r, 1.0) == INF, "powered air runs out")
	check(LifeSupport.seconds_left(r, 0.5) > LifeSupport.seconds_left(r, 0.0), "half power drains as fast")
	for i in 200:
		r = LifeSupport.step(r, 0.0, 1.0)
	check(r == 0.0, "air left after 200 s unpowered: %s" % r)
	r = LifeSupport.step(r, 0.9, 10.0)
	check(r == 0.0, "nine tenths of the power refilled the rooms")
	r = LifeSupport.step(r, 1.0, 10.0)
	check(r > 0.0 and r < LifeSupport.ROOM_AIR, "power back, rooms at %s" % r)
	check(LifeSupport.step(r, 1.0, 100.0) == LifeSupport.ROOM_AIR, "the rooms didn't fill")


func test_what_a_meteor_can_knock_out() -> void:
	for kind: String in ["o2_generator", "o2_relay", "solar_panel", "heater"]:
		check(LifeSupport.knockable(kind), "%s can't be knocked out" % kind)
	for kind: String in ["wall", "floor", "belt", "chest"]:
		check(not LifeSupport.knockable(kind), "%s can be knocked out" % kind)
	var d: Dictionary = JSON.parse_string(SaveData.new().to_json())
	d.pieces = {"device:1:1": {"kind": "o2_generator", "y": 0.0, "offline": true}}
	var r := SaveData.from_dict(d, false)
	check(r.error == "" and (r.data as SaveData).pieces["device:1:1"].offline == true, "offline generator didn't load: %s" % r.error)
	d.pieces = {"cell:1:1": {"kind": "floor", "y": 0.0, "offline": true}}
	check(SaveData.from_dict(d, false).data == null, "an offline floor loaded")
