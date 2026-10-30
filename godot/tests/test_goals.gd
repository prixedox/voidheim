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


func test_every_goal_can_be_checked() -> void:
	for i in Goals.LIST.size():
		check(not Goals.met(i, _blank()), "goal %s met by a blank game" % Goals.LIST[i][0])
