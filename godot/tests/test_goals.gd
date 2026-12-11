extends TestCase


func _blank() -> Dictionary:
	return {"inventory": {}, "stations": [], "built": {}, "planet": {}, "defeated": [], "ships": [], "body": "outhold", "shipping": false}


func test_a_new_game_starts_on_the_first_goal() -> void:
	check(Goals.advance(0, _blank()) == 0, "a new game passed its first goal")


func test_goals_met_out_of_order_are_passed_together() -> void:
	var s := _blank()
	s.inventory = {"stone": 5, "iron_ore": 3, "iron_ingot": 1}
	# The fabricator isn't down yet, so the ingot waits behind it.
	check(Goals.advance(0, s) == 1, "went past the fabricator: %d" % Goals.advance(0, s))
	s.stations = ["fabricator"]
	check(Goals.advance(1, s) == 3, "ingot already in hand wasn't counted: %d" % Goals.advance(1, s))


func test_a_ship_needs_a_cockpit_and_a_thruster() -> void:
	var s := _blank()
	var at := Goals.LIST.map(func(g: Array) -> String: return g[0]).find("ship")
	s.ships = [["cockpit", "armor"]]
	check(not Goals.met(at, s), "a ship without thrusters counted")
	s.ships = [["cockpit", "atmo_thruster"]]
	check(Goals.met(at, s), "a cockpit with a thruster didn't count")


func test_the_ship_goals_tell_of_the_fuel() -> void:
	# PT9: a ship built to the goal's words climbed past the escape height with no tank, and the system map
	# showed every trip shut for want of hydrogen no goal had mentioned.
	check((Goals.LIST[Goals.index("ship")][2] as String).contains("hydrogen tank"), "the ship goal doesn't ask for a hydrogen tank")
	var travel: String = Goals.LIST[Goals.index("travel")][2]
	check(travel.contains("hydrogen cells") and travel.contains("R"), "the travel goal doesn't say how to fuel: %s" % travel)


func test_every_goal_can_be_checked() -> void:
	for i in Goals.LIST.size():
		check(not Goals.met(i, _blank()), "goal %s met by a blank game" % Goals.LIST[i][0])


func test_breathing_comes_before_the_drawings() -> void:
	var at := Goals.index("records")
	check(at == Goals.index("breathable") + 1, "the drawings don't follow breathable air")
	check(not Goals.breathes(Goals.index("breathable")) and Goals.breathes(at), "breathes() wrong")
	var s := _blank()
	s["logs"] = PackedStringArray(HolderLogs.RECORDS.keys().slice(0, 9))
	check(not Goals.met(at, s), "nine of ten records counted as all")
	s["logs"] = PackedStringArray(HolderLogs.RECORDS.keys())
	check(Goals.met(at, s), "every record found didn't meet the goal")


func test_every_world_has_a_story_arc() -> void:
	for body: String in ["outhold", "cinder", "rime", "verdance", "shard_belt"]:
		# v12 S6: every one of a world's six wrecks holds a log (three before).
		check(HolderLogs.for_body(body).size() == 6, "%s has %d wreck logs" % [body, HolderLogs.for_body(body).size()])
		check(HolderLogs.records_for(body).size() == 2 and not HolderLogs.notes_for(body).is_empty(), "%s lacks records or notes" % body)
	var text := LogPanel._logs(PackedStringArray(["h13", "v10"]))
	check("SHARD BELT" in text and HolderLogs.LOGS.h13[1] in text and HolderLogs.RECORDS.v10[1] in text, "the log doesn't show the belt's chapter")
