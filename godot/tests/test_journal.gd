extends TestCase


func test_kills_count_per_kind_and_meet_the_creature() -> void:
	var s := {}
	Journal.kill(s, "crawler")
	Journal.kill(s, "crawler")
	Journal.kill(s, "stalker", true)
	check(int(s["killed:crawler"]) == 2 and int(s.kills) == 3 and int(s.bosses) == 1, "counts: %s" % [s])
	var rows := Journal.bestiary(s)
	check(rows.size() == 2 and rows[0].kind == "crawler" and rows[0].killed == 2, "bestiary: %s" % [rows])
	check(Journal.bestiary_count(s) == Vector2i(2, Creatures.DEFS.size()), "count of met kinds")


func test_meeting_twice_keeps_one_entry() -> void:
	var s := Journal.meet(Journal.meet({}, "crawler"), "crawler")
	check(s.size() == 1 and Journal.bestiary(s)[0].killed == 0, "met twice: %s" % [s])


func test_every_creature_has_habits_and_a_counter() -> void:
	for kind: String in Creatures.DEFS:
		var def: Dictionary = Creatures.DEFS[kind]
		check(not Journal.traits(def).is_empty(), "%s has no habits" % kind)
		check(Journal.weakness(def) != "", "%s has no counter" % kind)


func test_recipe_search_finds_by_name_ingredient_and_station() -> void:
	var all := Journal.recipes("", 0)
	check(all.size() == Recipes.DEFS.size(), "an empty search lists %d of %d" % [all.size(), Recipes.DEFS.size()])
	check(Journal.recipes("lichen", 0).any(func(r: Dictionary) -> bool: return r.id == "lichen_bread"), "lichen bread not found by its ingredient")
	check(Journal.recipes("galley", 0).all(func(r: Dictionary) -> bool: return r.station == "galley" or String(r.in).to_lower().contains("galley") or String(r.name).to_lower().contains("galley")), "a station search let others through")
	check(Journal.recipes("zzz-nothing", 0).is_empty(), "nonsense matched")
	var gated := all.filter(func(r: Dictionary) -> bool: return r.tier > 0)
	check(gated.all(func(r: Dictionary) -> bool: return r.locked), "a milestone recipe shown open with none done")
	check(Journal.recipes("", Milestones.TIERS.size()).all(func(r: Dictionary) -> bool: return not r.locked), "a recipe locked with every tier done")


func test_worlds_list_here_first_with_hours() -> void:
	var rows := Journal.worlds("cinder", {"outhold": {}, "cinder": {}}, {"time:cinder": 7200.0})
	check(rows.size() == 2 and rows[0].body == "cinder" and is_equal_approx(rows[0].hours, 2.0), "worlds: %s" % [rows])
	check(rows[1].stage == Terraform.STAGES[0][1], "a bare world's stage")


func test_stats_show_and_validate() -> void:
	check(Journal.shown("played", {"played": 3725.0}) == "1 h 02 min", "time shown %s" % Journal.shown("played", {"played": 3725.0}))
	check(Journal.shown("walked", {"walked": 2500.0}) == "2.5 km", "distance shown")
	check(Journal.valid({"kills": 3.0}) and Journal.valid({}), "good stats refused")
	check(not Journal.valid({"kills": -1.0}) and not Journal.valid([]) and not Journal.valid({"kills": "x"}), "bad stats let in")


func test_stats_survive_a_save_and_old_saves_load_empty() -> void:
	var s := SaveData.new()
	s.stats = {"kills": 4.0, "met:crawler": 1.0}
	var back := SaveData.parse(s.to_json())
	check(back.error == "" and back.data.stats == s.stats, "stats lost in a save: %s" % [back])
	var old := s.to_dict()
	old.erase("stats")
	var loaded := SaveData.parse(JSON.stringify(old))
	check(loaded.error == "" and (loaded.data.stats as Dictionary).is_empty(), "an old save without stats: %s" % [loaded])
	check(SaveData.CHARACTER_FIELDS.has("stats"), "stats don't go with the character")


func test_a_kill_counts_for_everyone_who_struck_it() -> void:
	# v14 Q3: a kill counts in the journal of everyone who struck it, not only the last blow's; nobody's
	# blow (0) is the authority's own.
	check(Journal.credited([5, 9], 9, 1) == [5, 9], "the helpers aren't all credited: %s" % [Journal.credited([5, 9], 9, 1)])
	check(Journal.credited([], 0, 1) == [1], "a kill by nobody's blow isn't the host's")
	check(Journal.credited([5], 7, 1) == [5, 7], "the last striker isn't credited")
	check(Journal.credited([5, 5], 5, 1) == [5], "a striker is credited twice")
