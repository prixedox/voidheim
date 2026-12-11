extends TestCase


func test_machines_raise_values_and_ti() -> void:
	var v := Terraform.step({}, {"heater": 2, "vent": 1}, 10.0)
	check_near(float(v.heat), 4.0, 0.001, "two heaters for 10 s")
	check_near(float(v.pressure), 3.0, 0.001, "one vent for 10 s")
	check_near(Terraform.ti(v), 7.0, 0.001, "TI is the weighted sum")


## v14 PT12: machines with less than full power are short of it; no machines, or full power, aren't.
func test_short_of_power() -> void:
	check(Terraform.short_of_power({"heater": 1}, 0.0), "an unpowered heater isn't short of power")
	check(Terraform.short_of_power({"heater": 2, "vent": 1}, 0.4), "machines at 40% aren't short of power")
	check(not Terraform.short_of_power({"heater": 1}, 1.0), "a fully powered heater is short of power")
	check(not Terraform.short_of_power({}, 0.0), "no machines are short of power")
	check(Hints.known("machine_power") and Hints.TEXTS.machine_power.contains("Solar"), "the hint saying why doesn't name the answer")


func test_stages_climb_in_order() -> void:
	var last := -1.0
	for s: Array in Terraform.STAGES:
		check(float(s[2]) > last, "stage %s not above the one before" % s[0])
		last = float(s[2])
	check(Terraform.stage_id({}) == "dead", "starts dead")
	check(Terraform.stage_id({"heat": 250.0}) == "haze", "250 TI is haze")
	check(Terraform.reached({"heat": 2000.0}, "haze") and Terraform.reached({"heat": 2000.0}, "blue_sky"), "2000 TI reached haze and blue sky")
	check(not Terraform.reached({"heat": 2000.0}, "rain"), "2000 TI not raining")


func test_atmosphere_moves_from_dead_to_living() -> void:
	var dead := Terraform.atmosphere({})
	var alive := Terraform.atmosphere({"heat": 300000.0, "pressure": 300000.0, "oxygen": 300000.0, "biomass": 300000.0})
	check((alive.sky_top as Color).b > (dead.sky_top as Color).b + 0.3, "sky did not turn blue")
	check(float(alive.ice) < 0.05 and float(dead.ice) > 0.95, "ice did not melt: %s → %s" % [dead.ice, alive.ice])
	check(float(alive.water_level) > float(dead.water_level), "water did not rise")
	check(float(dead.cloud_cover) == 0.0 and float(alive.cloud_cover) > 0.5, "clouds")


func test_progress_is_monotonic() -> void:
	var p := -1.0
	for t: float in [0.0, 100.0, 1000.0, 10000.0, 100000.0, 1200000.0, 5000000.0]:
		var now := Terraform.progress({"heat": t})
		check(now >= p, "progress fell at %s" % t)
		p = now
	check_near(p, 1.0, 0.0001, "full progress at the top")


func test_every_machine_can_be_built() -> void:
	for kind: String in Terraform.MACHINES:
		check(VoidBuild.PIECES.has(kind), "machine %s has no build piece" % kind)


func test_every_terraformer_can_be_built_and_draws_power() -> void:
	for kind: String in Terraform.MACHINES:
		check(VoidBuild.PIECES.has(kind) and VoidBuild.PIECES[kind].place == "device", "%s can't be built" % kind)
		check(Factory.TERRAFORM_POWER.has(kind), "%s draws no power" % kind)


func test_later_tiers_open_later_and_work_harder() -> void:
	var order := Terraform.STAGES.map(func(s: Array) -> String: return s[0])
	for pair: Array in [["heater", "heater_2"], ["vent", "vent_2"], ["heater_2", "fusion_heater"]]:
		var a: Dictionary = VoidBuild.PIECES[pair[0]]
		var b: Dictionary = VoidBuild.PIECES[pair[1]]
		check(order.find(b.get("stage", "dead")) > order.find(a.get("stage", "dead")), "%s opens no later than %s" % [pair[1], pair[0]])
		var rate := func(kind: String) -> float: return (Terraform.MACHINES[kind] as Dictionary).values().reduce(func(x: float, y: float) -> float: return x + y, 0.0)
		check(rate.call(pair[1]) >= rate.call(pair[0]) * 5.0, "%s isn't much stronger than %s" % [pair[1], pair[0]])
