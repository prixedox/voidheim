extends TestCase
## Terraforming the other worlds: Cinder's sunshades crust its lava over and take the bite out of its sun;
## warming Rime shortens its long nights as it thaws.


func test_sunshades_cool_cinder() -> void:
	var shaded := Terraform.step({}, {"sunshade": 3}, 10.0)
	check(is_equal_approx(float(shaded.shade), 30.0) and Terraform.ti(shaded) == 0.0, "sunshades made %s" % [shaded])
	check(Terraform.crust({}) == 0.0 and Terraform.crust({"shade": Terraform.SHADE_ENDS}) == 1.0, "crust wrong")
	var raw := Cold.chill(1.0, 0.0, "cinder", 0.0)
	check(raw > 0.0 and Cold.chill(1.0, 0.0, "cinder", 0.0, 0.5) < raw and Cold.chill(1.0, 0.0, "cinder", 0.0, 1.0) == 0.0, "shade doesn't cool Cinder's sun")
	check(Cold.chill(0.0, 0.0, "outhold", 0.0, 1.0) == Cold.chill(0.0, 0.0, "outhold", 0.0), "shade changed Outhold's night")
	var s := SaveData.new()
	s.planet = {"heat": 5.0, "shade": 120.0}
	var back := SaveData.parse(s.to_json())
	check(back.data != null and (back.data as SaveData).planet.shade == 120.0, "shade lost in a save: %s" % [back.error])


func test_rime_nights_shorten_as_it_thaws() -> void:
	var dark := 0
	var warm := 0
	for i in 200:
		var t := SkyCycle.DAY_SECONDS * i / 200.0
		if SkyCycle.daylight_at(t, "rime") < 0.1:
			dark += 1
		if SkyCycle.daylight_at(t, "rime", Cold.ENDS_AT_HEAT) < 0.1:
			warm += 1
	check(warm < dark, "a thawed Rime's nights are no shorter (%d vs %d of 200)" % [warm, dark])
	check(SolarSystem.night("outhold", 99999.0).drop == SolarSystem.night("outhold").drop, "Outhold's night changed with heat")
	check(VoidBuild.PIECES.sunshade.body == "cinder" and Terraform.MACHINES.has("sunshade") and Factory.TERRAFORM_POWER.has("sunshade"), "the sunshade isn't wired up")


func test_a_thawed_rimes_shorter_night_brings_no_meteors_and_wakes_sooner() -> void:
	var taken := 0
	for w in 200:
		if Meteors.at_night(w, "rime") and not Meteors.at_night(w, "rime", Cold.ENDS_AT_HEAT):
			taken += 1
		check(not Meteors.at_night(w, "rime", Cold.ENDS_AT_HEAT) or Meteors.at_night(w, "rime"), "warmth made window %d night" % w)
	check(taken > 0, "no meteor window is taken from a thawed Rime's night")
	var midnight := 0.0
	check(Rest.wake_at(midnight, "rime", Cold.ENDS_AT_HEAT) < Rest.wake_at(midnight, "rime"), "a thawed Rime's mornings don't come sooner")
