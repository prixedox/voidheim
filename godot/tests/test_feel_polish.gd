extends TestCase


## The ground gets wetter as terraforming goes on: dry until First Rain, soaked in a Living World, never
## drying out as the TI climbs.
func test_wetness_follows_the_stages() -> void:
	check(Terraform.wetness({}) == 0.0, "a dead moon's ground is wet")
	check(Terraform.wetness({"biomass": 17000.0}) == 0.0, "wet before First Rain")
	check(Terraform.wetness({"biomass": 20000000.0}) == 1.0, "a Living World isn't soaked")
	var last := 0.0
	for s: Array in Terraform.STAGES:
		var w := Terraform.wetness({"biomass": float(s[2])})
		check(w >= last, "%s is drier than the stage before" % s[0])
		last = w
	check(Terraform.wetness({"biomass": 1200000.0}) > 0.4, "breathable air still looks dry")


## Night sounds come with life: silent by day and before Insects; insects from Insects, frogs from Fish.
func test_night_chorus_by_stage() -> void:
	var grass := {"biomass": 300000.0}
	var insects := {"biomass": 6000000.0}
	var fish := {"biomass": 10000000.0}
	var living := {"biomass": 20000000.0}
	check(Terraform.night_chorus(grass, 1.0).values().all(func(v: float) -> bool: return v == 0.0), "night sounds at Grass")
	check(Terraform.night_chorus(living, 0.0).values().all(func(v: float) -> bool: return v == 0.0), "night sounds by day")
	var at_insects := Terraform.night_chorus(insects, 1.0)
	check(at_insects.crickets > 0.3 and at_insects.frogs == 0.0, "insects: %s" % [at_insects])
	check(Terraform.night_chorus(fish, 1.0).frogs > 0.3, "no frogs at Fish")
	var full := Terraform.night_chorus(living, 1.0)
	check(full.crickets == 1.0 and full.frogs == 1.0, "a Living World's night isn't full: %s" % [full])


## The night's sounds render, and the night beds loop.
func test_night_beds_render() -> void:
	for name: String in ["crickets", "frogs"]:
		var s := VoidSynth.make(name)
		var peak := 0.0
		for v in s:
			peak = maxf(peak, absf(v))
		check(s.size() > VoidSynth.RATE and peak > 0.1 and peak <= 1.0, "%s: %d samples, peak %s" % [name, s.size(), peak])
		check(VoidSynth.LOOPS.has(name), "%s doesn't loop" % name)


## Frogs call only by the water: full at the edge, fading out within earshot, silent far inland.
func test_frogs_only_by_water() -> void:
	var living := {"biomass": 20000000.0}
	# A lake west of x = 0: ground 5 m under the water east of it rises 1 m per metre inland.
	var ground := func(x: float, _z: float) -> float: return x - 5.0
	check(Terraform.shore(ground, -3.0, 0.0, 0.0) == 1.0, "in the lake isn't by the water")
	var near := Terraform.shore(ground, 12.0, 0.0, 0.0)
	var far := Terraform.shore(ground, 40.0, 0.0, 0.0)
	check(near > far and far > 0.0, "the shore doesn't fade: %s near, %s farther" % [near, far])
	check(Terraform.shore(ground, 200.0, 0.0, 0.0) == 0.0, "frogs heard 200 m inland")
	check(Terraform.night_chorus(living, 1.0, 0.0).frogs == 0.0, "frogs croak far from water")
	check(Terraform.night_chorus(living, 1.0, 0.0).crickets == 1.0, "inland crickets hushed with the frogs")
	check(Terraform.night_chorus(living, 1.0, 1.0).frogs == 1.0, "a lakeside night isn't full")
