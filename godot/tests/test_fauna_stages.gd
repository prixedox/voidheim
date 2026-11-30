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


## A grazer walks on its legs: a trot, diagonal legs together and the pairs opposite, swinging as far as
## SWING while walking, still while it stands; and its mesh splits into a body and four legs.
func test_grazer_legs_trot() -> void:
	for stride: float in [0.0, 0.7, 2.0, 4.4]:
		var still := Fauna.leg_swing(stride, 0.0)
		check(Array(still).all(func(a: float) -> bool: return a == 0.0), "legs swing standing still: %s" % still)
		var walk := Fauna.leg_swing(stride, 1.0)
		check(is_equal_approx(walk[0], walk[3]) and is_equal_approx(walk[1], walk[2]) and is_equal_approx(walk[0], -walk[1]), "not a trot: %s" % walk)
	check(is_equal_approx(absf(Fauna.leg_swing(PI / 2.0, 1.0)[0]), Fauna.SWING), "a full stride doesn't reach SWING")
	check(absf(Fauna.leg_swing(PI / 2.0, 0.5)[0]) < absf(Fauna.leg_swing(PI / 2.0, 1.0)[0]), "a slow walk swings as far as a full one")
	var parts := Fauna._split_legs(Fauna._wildlife_mesh("grazer"))
	check((parts.legs as Array).size() == 4, "%d legs" % (parts.legs as Array).size())
	for leg: ArrayMesh in parts.legs:
		check(leg.get_surface_count() >= 2, "a leg without its hoof (%d surfaces)" % leg.get_surface_count())
