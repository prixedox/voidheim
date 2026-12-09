extends TestCase
## v12 story: the pilot's diary, the endings, the side goals and the wreck logs that fill every wreck.


func test_every_wreck_holds_a_log() -> void:
	for body: String in ["outhold", "cinder", "rime", "verdance", "shard_belt"]:
		check(HolderLogs.for_body(body).size() == Wrecks.PER_WORLD, "%s has %d wreck logs for %d wrecks" % [body, HolderLogs.for_body(body).size(), Wrecks.PER_WORLD])


func test_diary_triggers_are_known() -> void:
	for id: String in Story.DIARY:
		var trigger: String = Story.DIARY[id][0]
		var kind := trigger.get_slice(":", 0)
		var arg := trigger.get_slice(":", 1)
		match kind:
			"goal":
				check(Goals.LIST.any(func(g: Array) -> bool: return g[0] == arg), "%s waits on unknown goal %s" % [id, arg])
			"visit":
				check(SolarSystem.BODIES.has(arg), "%s waits on unknown body %s" % [id, arg])
			"stage":
				check(Terraform.STAGES.any(func(s: Array) -> bool: return s[0] == arg), "%s waits on unknown stage %s" % [id, arg])
			"boss":
				check(Bosses.DEFS.has(arg), "%s waits on unknown boss %s" % [id, arg])
			"log":
				check(HolderLogs.LOGS.has(arg) or HolderLogs.NOTES.has(arg) or HolderLogs.RECORDS.has(arg), "%s waits on unknown log %s" % [id, arg])
			"start", "beacon":
				pass
			_:
				check(false, "%s has unknown trigger %s" % [id, trigger])


func test_diary_comes_due_once() -> void:
	var state := {"goal": 1, "visited": ["outhold"], "planet": {}, "defeated": [], "logs": [], "beacon": 0}
	var due := Story.due(state, PackedStringArray())
	check(due == PackedStringArray(["d01"]), "a fresh game's diary: %s" % [due])
	check(Story.due(state, due).is_empty(), "an entry came due twice")
	state.logs = ["h19"]
	state.visited = ["outhold", "cinder"]
	check(Story.due(state, due) == PackedStringArray(["d07", "d08"]), "the turn didn't come with the recall log")


func test_two_endings() -> void:
	check(Story.ending_variant({}) == "kept", "a dead moon ends as anything but kept")
	check(Story.ending_lines("living").size() > 3 and Story.ending_lines("kept").size() > 3, "an ending is too short")
	check(Story.ending_lines("living") != Story.ending_lines("kept"), "the endings are the same")
	check(Story.opening_lines().size() >= 3, "no opening")


func test_side_goals_three_to_a_world_with_real_rewards() -> void:
	var per := {}
	for id: String in Goals.SIDE:
		var g: Dictionary = Goals.SIDE[id]
		per[g.world] = int(per.get(g.world, 0)) + 1
		for item: String in g.reward:
			check(Items.DEFS.has(item), "%s rewards unknown item %s" % [id, item])
		if g.kind == "boss":
			check(Bosses.DEFS.has(g.arg), "%s waits on unknown boss %s" % [id, g.arg])
		if g.kind == "carry":
			check(Items.DEFS.has(g.arg), "%s asks unknown item %s" % [id, g.arg])
	check(per.size() == 5 and per.values().all(func(n: int) -> bool: return n == 3), "side goals per world: %s" % [per])


func test_side_goals_met_and_paid_once() -> void:
	var state := {"inventory": {}, "defeated": ["queen"], "logs": []}
	check(Goals.sides_due(state, PackedStringArray()) == PackedStringArray(["outhold_queen"]), "beating the queen")
	check(Goals.sides_due(state, PackedStringArray(["outhold_queen"])).is_empty(), "paid twice")
	var logs: Array = []
	logs.append_array(HolderLogs.for_body("rime"))
	logs.append_array(HolderLogs.notes_for("rime"))
	check(Goals.side_met("rime_story", {"logs": logs}), "every Rime story read isn't the Rime story goal")


func test_saves_keep_diary_and_sides() -> void:
	var s := SaveData.new()
	s.logs = PackedStringArray(["h01", "d01"])
	s.sides = PackedStringArray(["outhold_queen"])
	var back := SaveData.parse(JSON.stringify(s.to_dict()))
	check(back.error == "" and back.data.logs.has("d01") and back.data.sides.has("outhold_queen"), "save lost the story: %s" % [back.error])
	var d := s.to_dict()
	d.erase("sides")
	check(SaveData.parse(JSON.stringify(d)).error == "", "an old save without sides didn't load")


func test_each_world_opens_once() -> void:
	check(Story.first_landing(PackedStringArray(), "outhold"), "a new character's first world doesn't open")
	check(not Story.first_landing(PackedStringArray(["outhold"]), "outhold"), "Outhold opens again")
	check(Story.first_landing(PackedStringArray(["outhold"]), "rime"), "Rime's first landing doesn't open")
	check(not Story.first_landing(PackedStringArray(), "outhold", true), "a guest's opening plays before the host's world arrives")
	for body: String in SolarSystem.BODIES:
		if SolarSystem.BODIES[body].get("landable", false) and body != "outhold":
			check(Story.arrival_lines(body).size() == 2, "%s has no arrival lines" % body)


func test_the_pod_cools_as_it_comes_down() -> void:
	# v14 Y1: white hot high up, cooling as the air thickens, still glowing (and smoking) by the ground.
	check(is_equal_approx(Story.reentry_heat(0.0), 1.0), "the pod starts its fall cold")
	check(Story.reentry_heat(0.9) < Story.reentry_heat(0.5), "the pod doesn't cool on the way down")
	check(Story.reentry_heat(1.0) > 0.1, "the pod is cold by the ground")
	check(Story.reentry_heat(2.0) == Story.reentry_heat(1.0), "past the ground the heat runs on")
