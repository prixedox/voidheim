extends TestCase
## v12 T7: new-game presets, Custom tuning, Creative and seeds (Hardship.tune and friends).


func test_standard_and_old_saves_change_nothing() -> void:
	var t := Hardship.tune("frontier", {})
	for key: String in Hardship.SCALE_ORDER:
		check(is_equal_approx(float(t[key]), 1.0), "an empty tuning's %s isn't 1: %s" % [key, t[key]])
	check(t.drops == true and t.creative == false, "an empty tuning on Frontier: %s" % [t])
	check(Hardship.scale_cost({"plate": 3}, 1.0) == {"plate": 3}, "Standard costs changed")
	check(Hardship.ladder(Milestones.TIERS, 1.0) == Milestones.TIERS, "Standard ladder changed")
	check(Hardship.preset_of("frontier", {}) == "standard", "an old save isn't Standard")
	check(is_equal_approx(Hardship.damage("ironman", {}), float(Hardship.MODES.ironman.damage)), "the death mode's damage was lost")


func test_presets_scale_costs_and_ladders() -> void:
	var hard: Dictionary = Hardship.PRESETS.hard
	var t := Hardship.tune(hard.mode, hard.tuning)
	check(float(t.costs) > 1.0 and float(t.air) > 1.0 and float(t.density) > 1.0, "Hard isn't harder: %s" % [t])
	check(Hardship.scale_cost({"plate": 4, "wire": 1}, 1.25) == {"plate": 5, "wire": 2}, "costs round up")
	check(Hardship.scale_cost({"plate": 4}, 0.5) == {"plate": 2}, "costs halve")
	check(Hardship.scale_cost({"plate": 1}, 0.5) == {"plate": 1}, "a cost fell below one")
	var ladder := Hardship.ladder(Milestones.TIERS, 2.0)
	check(ladder.size() == Milestones.TIERS.size(), "the ladder lost tiers")
	check(int(ladder[0].cost.plate) == 2 * int(Milestones.TIERS[0].cost.plate), "tier 1 didn't double")
	check(Milestones.TIERS[0].cost.plate == 20, "scaling a ladder changed Milestones.TIERS itself")
	for id: String in Hardship.PRESET_ORDER:
		check(Hardship.valid_tuning(Hardship.PRESETS[id].tuning), "preset %s has a bad tuning" % id)
		if id != "custom":
			check(Hardship.preset_of(Hardship.PRESETS[id].mode, Hardship.PRESETS[id].tuning) == id, "preset %s doesn't name itself" % id)


func test_creative_is_free_and_harmless() -> void:
	var t := Hardship.tune("pioneer", {"creative": true})
	check(float(t.costs) == 0.0 and float(t.damage) == 0.0 and float(t.air) == 0.0 and not t.drops, "Creative: %s" % [t])
	check(Hardship.scale_cost({"plate": 9}, 0.0).is_empty(), "Creative still costs")
	check(Recipes.make("plate", {}, ["smelter", "fabricator"], 0.0) != null or not Recipes.DEFS.has("plate"), "a free recipe wasn't made from nothing")


func test_custom_tuning_is_checked_and_described() -> void:
	check(Hardship.valid_tuning({"air": 1.5, "drops": false}), "a fine custom tuning refused")
	check(not Hardship.valid_tuning({"air": 9.0}), "air beyond its range accepted")
	check(not Hardship.valid_tuning({"gravity": 1.0}), "an unknown key accepted")
	check(not Hardship.valid_tuning({"drops": 1}), "a non-bool drops accepted")
	check(not Hardship.valid_tuning([]), "an array accepted")
	var d := Hardship.describe("frontier", {"air": 1.5, "drops": false})
	check(d.begins_with("Custom") and d.contains("Air use") and d.contains("pack kept"), "describe: %s" % d)


func test_tuning_survives_a_save_and_old_saves_load() -> void:
	var s := SaveData.new()
	s.tuning = {"costs": 0.75, "density": 1.5}
	var back := SaveData.parse(JSON.stringify(s.to_dict()))
	check(back.error == "" and back.data.tuning == s.tuning, "tuning lost in a save: %s" % [back])
	var old := s.to_dict()
	old.erase("tuning")
	back = SaveData.parse(JSON.stringify(old))
	check(back.error == "" and back.data.tuning.is_empty(), "an old save without tuning: %s" % [back])
	old.tuning = {"costs": 50}
	check(SaveData.parse(JSON.stringify(old)).error != "", "a bad tuning loaded")


func test_seeds_from_numbers_and_words() -> void:
	check(Hardship.seed_from("12345") == 12345, "a typed number isn't the seed")
	check(Hardship.seed_from(" outhold ") == Hardship.seed_from("outhold"), "words don't make the same seed")
	var w := Hardship.seed_from("a red moon")
	check(w >= 1 and w <= 1999999999, "a hashed seed out of range: %d" % w)
	check(Hardship.seed_from("0") >= 1, "seed 0 used")
	var r := Hardship.random_seed()
	check(r >= 1 and r <= 1999999999, "a random seed out of range: %d" % r)
