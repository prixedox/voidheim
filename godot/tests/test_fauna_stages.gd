extends TestCase


## Life around you grows with the stages: none on a dead moon, fish and insects at Grass, more of them
## at Insects and Fish, herds at Animals, birds in a Living World.
func test_counts_by_stage() -> void:
	var at := func(stage: String) -> Dictionary:
		for s: Array in Terraform.STAGES:
			if s[0] == stage:
				return Fauna.counts({"biomass": float(s[2])})
		return {}
	check(at.call("dead").values().all(func(n: int) -> bool: return n == 0), "life on a dead moon")
	var grass: Dictionary = at.call("grass")
	check(grass.fish > 0 and grass.insects > 0 and grass.grazers == 0 and grass.birds == 0, "grass: %s" % [grass])
	check(at.call("insects").insects > grass.insects and at.call("fish").fish > grass.fish, "no more insects or fish later")
	check(at.call("animals").grazers > 0 and at.call("animals").birds == 0, "animals: %s" % [at.call("animals")])
	var living: Dictionary = at.call("living")
	check(living.birds > 0 and living.grazers >= at.call("animals").grazers, "living: %s" % [living])
	for k: String in living:
		check(int(living[k]) <= int({"fish": Fauna.FISH, "insects": Fauna.INSECTS, "grazers": Fauna.GRAZERS, "birds": Fauna.BIRDS}[k]), "%s beyond its multimesh" % k)
