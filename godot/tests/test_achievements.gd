extends TestCase


func test_thirty_marks_each_with_a_title_icon_and_colour() -> void:
	check(Achievements.DEFS.size() == 30, "marks: %d" % Achievements.DEFS.size())
	for id: String in Achievements.DEFS:
		var d: Dictionary = Achievements.DEFS[id]
		check(d.title != "" and d.text != "" and d.icon != "", "%s lacks words or a glyph" % id)
		check(Achievements.COLORS.has(d.kind), "%s has an unknown kind %s" % [id, d.kind])


func test_every_boss_and_world_has_a_mark() -> void:
	for kind: String in Bosses.DEFS:
		check(Achievements.known("boss_" + kind), "no mark for boss %s" % kind)
	for w in Achievements.WORLDS:
		check(SolarSystem.BODIES.has(w) and Achievements.known("visit_" + w), "no mark for world %s" % w)


func test_nothing_done_earns_nothing() -> void:
	check(Achievements.check({}).is_empty(), "earned from nothing: %s" % [Achievements.check({})])


func test_facts_earn_their_marks() -> void:
	var stats := {"mined": 3.0, "kills": 120.0, "killed:queen": 1.0, "walked": 51000.0, "coop": 90.0}
	var got := Achievements.check({"stats": stats, "goal": Goals.LIST.size(), "bodies": ["outhold", "rime"],
		"outhold_stage": Terraform.STAGES.size() - 1, "beacon_lit": true, "ending": "living", "max_level": Gear.MAX_LEVEL})
	for id: String in ["first_ore", "first_room", "factory", "ship", "visit_outhold", "visit_rime", "boss_queen", "stage_living",
			"ending_living", "kills_100", "walked_50", "coop", "master_gear"]:
		check(got.has(id), "%s not earned: %s" % [id, got])
	for id: String in ["visit_cinder", "boss_rime_wyrm", "ending_kept", "kills_500", "flown_200", "all_logs", "gourmet"]:
		check(not got.has(id), "%s earned too soon" % id)


func test_goal_marks_wait_for_their_goal_to_be_done() -> void:
	var shelter := 0
	for i in Goals.LIST.size():
		if Goals.LIST[i][0] == "shelter":
			shelter = i
	check(not Achievements.earned("first_room", {"goal": shelter}), "the room counted while still the goal")
	check(Achievements.earned("first_room", {"goal": shelter + 1}), "the room not counted once done")


func test_untouched_needs_two_clean_hours_on_one_world() -> void:
	check(Achievements.untouched({"time:rime": 7300.0}), "two clean hours didn't count")
	check(not Achievements.untouched({"time:rime": 7300.0, "deaths:rime": 1.0}), "a death there still counted")
	check(not Achievements.untouched({"time:rime": 3600.0}), "one hour counted")


func test_gourmet_needs_every_food() -> void:
	var s := {}
	for f: String in Food.DEFS:
		s["ate:" + f] = 1.0
	check(Achievements.earned("gourmet", {"stats": s}), "every food eaten didn't count")
	s.erase("ate:" + Food.DEFS.keys()[0])
	check(not Achievements.earned("gourmet", {"stats": s}), "one food short still counted")


func test_fresh_lists_only_new_marks() -> void:
	var had := PackedStringArray(["first_ore"])
	check(Achievements.fresh(had, PackedStringArray(["first_ore", "ship"])) == PackedStringArray(["ship"]), "fresh marks")


func test_saves_keep_marks_and_old_saves_load_none() -> void:
	check(Achievements.valid([]) and Achievements.valid(["ship", "coop"]), "good lists refused")
	check(not Achievements.valid(["ship", "ship"]) and not Achievements.valid(["nope"]) and not Achievements.valid("ship"), "bad lists taken")
	var s := SaveData.new()
	s.achievements = PackedStringArray(["first_ore", "ship"])
	var d := s.to_dict()
	var back := SaveData.parse(JSON.stringify(d))
	check(back.error == "" and back.data.achievements == s.achievements, "marks lost in a save: %s" % [back.error])
	d.erase("achievements")
	back = SaveData.parse(JSON.stringify(d))
	check(back.error == "" and back.data.achievements.is_empty(), "an old save didn't load with none: %s" % [back.error])
	check(SaveData.CHARACTER_FIELDS.has("achievements"), "marks don't travel with the character")


func test_journal_lists_earned_then_the_rest() -> void:
	var text := JournalPanel.achievements_text(PackedStringArray(["ship"]))
	check(text.contains("1 of 30") and text.contains("Lift") and text.contains("Still to earn"), text)
