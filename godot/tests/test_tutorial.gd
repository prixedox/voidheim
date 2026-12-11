extends TestCase
## v12 T1: the first hour's tutorial, step by step from the crash to a room with air.


func _state(extra: Dictionary = {}) -> Dictionary:
	var s := {"seconds": 0.0, "turned": 0.0, "walked": 0.0, "inventory": {}, "stations": [], "built": {}, "goal": 0}
	s.merge(extra, true)
	return s


func test_steps_come_in_order_one_at_a_time() -> void:
	var told := PackedStringArray()
	check(Tutorial.current(told) == 0 and Tutorial.STEPS[0].id == "crash", "the flow doesn't start at the crash")
	told = Tutorial.advance(told, _state())
	check(Tutorial.current(told) == 0, "the crash card left before its time")
	# Looking and walking done already don't skip the crash card's wait, then go together.
	told = Tutorial.advance(told, _state({"seconds": 1.0, "turned": 9.0, "walked": 99.0}))
	check(Tutorial.current(told) == 0, "steps jumped ahead of the crash")
	told = Tutorial.advance(told, _state({"seconds": Tutorial.CRASH_SECONDS, "turned": 9.0, "walked": 99.0}))
	check(Tutorial.STEPS[Tutorial.current(told)].id == "drill", "look and walk didn't follow the crash: %s" % [told])
	told = Tutorial.advance(told, _state({"seconds": 99.0, "turned": 9.0, "walked": 99.0, "inventory": {"oxygen_canister": 1}}))
	check(Tutorial.STEPS[Tutorial.current(told)].id == "drill", "a canister skipped the drill step")


func test_every_step_can_be_met_and_the_flow_ends() -> void:
	var s := _state({"seconds": 99.0, "turned": 9.0, "walked": 99.0, "inventory": {"stone": 3, "oxygen_canister": 1},
		"stations": ["fabricator", "smelter"], "built": {"o2_generator": 1}})
	var told := Tutorial.advance(PackedStringArray(), s)
	check(Tutorial.current(told) == -1, "a full state left a step: %s" % [told])
	for step: Dictionary in Tutorial.STEPS:
		check(told.has(Tutorial.told_id(step.id)), "%s not kept" % step.id)


func test_an_old_save_past_the_goals_skips_what_it_did() -> void:
	var s := _state({"seconds": 99.0, "turned": 9.0, "walked": 99.0, "goal": Goals.index("heater")})
	var told := Tutorial.advance(PackedStringArray(), s)
	check(Tutorial.current(told) == -1, "a save past the shelter goal still had steps: %s" % [told])


func test_skip_and_saves() -> void:
	var told := Tutorial.skip(PackedStringArray())
	check(Tutorial.current(told) == -1, "skipping left the flow on")
	check(Tutorial.skip(told).size() == told.size(), "skipping twice added twice")
	# Steps and the skip live in SaveData.told, so the save check must know them; a made-up one it doesn't.
	check(Hints.known("tut_skip") and Hints.known("tut_drill"), "the save check rejects tutorial entries")
	check(not Hints.known("tut_nonsense"), "the save check takes a made-up step")


func test_cards_name_their_key() -> void:
	for i in Tutorial.STEPS.size():
		var step: Dictionary = Tutorial.STEPS[i]
		var text := Tutorial.card(i, "KEY")
		check(text != "" and not text.contains("%s"), "step %s card unfilled" % step.id)
		check((step.action == "") != (step.text as String).contains("%s"), "step %s key and text disagree" % step.id)
		if step.action != "":
			check(Controls.ACTIONS.has(step.action), "step %s names an unknown action %s" % [step.id, step.action])
	check(Tutorial.progress(0) == "1 / %d" % Tutorial.STEPS.size(), "progress reads wrong")


## v14 PT7: the home plains (all basalt, out to TerrainGen.HOME_PLAINS) give stone, iron ore and ice; the
## chain's room needs an oxygen generator, and its copper ingot needs ore from farther out. Every raw item
## the chain needs that the plains don't give is named on the room's card, so a player knows to go out.
func test_the_room_card_names_what_the_plains_dont_give() -> void:
	var plains := {}
	for row: Array in Nodes.BY_REGION[TerrainGen.Region.BASALT]:
		if row[0] != "":
			plains.merge(Nodes.KINDS[row[0]].drops)
	var need := {}
	for id: String in ["oxygen_canister", "fabricator_kit", "smelter_kit"]:
		need.merge(Recipes.DEFS[id].in)
	for kind: String in ["floor", "wall", "roof", "o2_generator"]:
		need.merge(VoidBuild.PIECES[kind].cost)
	var raw := {}
	for id: String in need:
		if Recipes.DEFS.has(id) and Recipes.DEFS[id].station == "smelter":
			raw.merge(Recipes.DEFS[id].in)
		else:
			raw[id] = true
	var card := Tutorial.card(Tutorial.index("room"), "B").to_lower()
	var missing := 0
	for id: String in raw:
		if not plains.has(id):
			missing += 1
			check(card.contains(Items.display_name(id).to_lower()), "the room card doesn't say where %s is" % id)
	check(missing > 0, "the plains give everything now; this test has nothing left to hold")


func test_setting_round_trips() -> void:
	var r := VoidSettings.parse("tutorial=false")
	check(r.errors.is_empty() and r.settings.tutorial == false, "tutorial=false didn't parse")
	check(VoidSettings.parse(VoidSettings.format(r.settings)).settings.tutorial == false, "the setting didn't survive a save")
	check(VoidSettings.parse("").settings.tutorial == true, "the tutorial isn't on by default")
	check(not VoidSettings.parse("tutorial=maybe").errors.is_empty(), "a bad value passed")
