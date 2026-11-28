extends TestCase


## After Breathable Air come five stages of life, each opening the machine that brings the next; the
## tier-3 machines can climb from the air to a Living World.
func test_life_stages() -> void:
	var ids: Array = Terraform.STAGES.map(func(s: Array) -> String: return s[0])
	check(ids.slice(ids.find("breathable")) == ["breathable", "flowers", "insects", "fish", "animals", "living"], "stages after the air: %s" % [ids])
	for i in range(1, Terraform.STAGES.size()):
		check(float(Terraform.STAGES[i][2]) > float(Terraform.STAGES[i - 1][2]), "stage %s doesn't need more TI" % Terraform.STAGES[i][0])
	var opens := {"insect_hive": "flowers", "fish_farm": "insects", "animal_feeder": "fish", "biodome": "breathable", "heater_3": "breathable", "vent_3": "breathable"}
	for kind: String in opens:
		check(VoidBuild.PIECES[kind].stage == opens[kind], "%s opens at %s" % [kind, VoidBuild.PIECES[kind].stage])
		check(Terraform.MACHINES.has(kind) and Factory.TERRAFORM_POWER.has(kind), "%s doesn't terraform or draw power" % kind)
	# A full tier-3 park climbs from the air to a living world in a few hours of play.
	var park := {"heater_3": 4, "vent_3": 4, "biodome": 4, "insect_hive": 4, "fish_farm": 4, "animal_feeder": 4}
	var per_s := Terraform.ti(Terraform.step({}, park, 1.0))
	var hours := (20000000.0 - 1200000.0) / per_s / 3600.0
	check(hours > 0.5 and hours < 4.0, "a full park takes %.1f h from the air to a living world" % hours)
	check(is_equal_approx(Terraform.progress({"heat": 1200000.0}), 1.0), "the look's scale moved off breathable")
