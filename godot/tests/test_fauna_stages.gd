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


## Insects glow at night as fireflies only from the Insects stage; flowers grow from the Flowers stage.
func test_fireflies_and_flowers() -> void:
	var grass := {"biomass": 300000.0}
	var insects := {"biomass": 6000000.0}
	check(Fauna.firefly_glow(grass, 1.0) == Fauna.firefly_glow(grass, 0.0), "fireflies before the Insects stage")
	check(Fauna.firefly_glow(insects, 1.0) > Fauna.firefly_glow(insects, 0.0) * 3.0, "no fireflies at night")
	check(not Flora.layer_open("flowers", grass) and Flora.layer_open("flowers", {"biomass": 3000000.0}), "flowers open at the wrong stage")
