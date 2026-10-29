extends TestCase


func test_machines_raise_values_and_ti() -> void:
	var v := Terraform.step({}, {"heater": 2, "vent": 1}, 10.0)
	check_near(float(v.heat), 12.0, 0.001, "two heaters for 10 s")
	check_near(float(v.pressure), 9.0, 0.001, "one vent for 10 s")
	check_near(Terraform.ti(v), 21.0, 0.001, "TI is the weighted sum")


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
		check(Build.PIECES.has(kind), "machine %s has no build piece" % kind)


func test_quality_presets() -> void:
	check(Quality.next("low") == "medium" and Quality.next("high") == "low", "preset cycle")
	check(Quality.parse("high\n").quality == "high" and Quality.parse("high").error == "", "parse high")
	check(Quality.parse("ultra").error != "", "accepted an unknown preset")
	for name: String in Quality.ORDER:
		check(Quality.PRESETS.has(name), "no preset %s" % name)
