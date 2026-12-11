extends TestCase


## You sleep only in the dark and wake at the morning's light, never past a day.
func test_sleep_window() -> void:
	var midnight := SkyCycle.DAY_SECONDS * 2.0
	var noon := SkyCycle.DAY_SECONDS * 2.5
	check(Rest.can_sleep(midnight, "outhold") and not Rest.can_sleep(noon, "outhold"), "sleep window wrong")
	var wake := Rest.wake_at(midnight, "outhold")
	check(wake > midnight and wake < midnight + SkyCycle.DAY_SECONDS * 0.5, "woke at %s" % wake)
	check(SkyCycle.daylight_at(wake, "outhold") >= Rest.WAKE_LIGHT, "woke in the dark")
	check(Rest.wake_at(midnight, "rime") > wake, "Rime's long night ended as early as Outhold's")


## The claimed bed saves with its world and must name a bed.
func test_bed_save() -> void:
	var s := SaveData.new()
	s.pieces = {"device:1:1": {"kind": "bed", "y": 0.0}, "device:2:1": {"kind": "table", "y": 0.0}}
	s.bed = "device:1:1"
	var back: Dictionary = SaveData.from_dict(JSON.parse_string(s.to_json()), false)
	check(back.error == "" and back.data.bed == "device:1:1", "bed lost: %s" % back.error)
	var d: Dictionary = JSON.parse_string(s.to_json())
	d.bed = "device:2:1"
	check(SaveData.from_dict(d, false).error != "", "a table accepted as a bed")
	check(SaveData.WORLD_FIELDS.has("bed"), "the bed isn't the world's")


## Comfort counts each kind once (two curios are one), ignores machines, and lengthens Rested.
func test_comfort() -> void:
	check(Rest.comfort([]) == 1, "an empty room isn't comfort 1")
	check(Rest.comfort(["bed", "chair", "o2_generator"]) == 3, "machines counted, or kinds missed")
	check(Rest.comfort(["crystal_display", "meteor_display"]) == 2, "two curios counted twice")
	check(Rest.rested_for(5) > Rest.rested_for(2), "comfort doesn't lengthen Rested")
	var v := Vitals.new()
	v.stamina = 10.0
	var slow: Vitals = v.step({"dt": 1.0})
	var fast: Vitals = v.step({"dt": 1.0, "stamina_scale": Rest.REST_STAMINA})
	check(fast.stamina > slow.stamina, "Rested stamina comes back no faster")


## v14 PT11: Rested is the character's and survives a save; older saves load not rested, and a save can't
## claim more of it than its comfort gives.
func test_rested_saves() -> void:
	var s := SaveData.new()
	s.rested = [250.5, 3]
	var back: Dictionary = SaveData.parse(s.to_json())
	check(back.error == "" and back.data.rested == [250.5, 3], "Rested lost in a save: %s %s" % [back.error, back.data.rested if back.data else null])
	var d: Dictionary = JSON.parse_string(s.to_json())
	d.erase("rested")
	back = SaveData.from_dict(d, false)
	check(back.error == "" and back.data.rested == [0.0, 0], "an old save loaded rested: %s" % [back])
	for bad: Variant in [[Rest.rested_for(2) + 1.0, 2], [10.0, 2.5], [-1.0, 1], [10.0, Rest.max_comfort() + 1], [10.0], "rested"]:
		d["rested"] = bad
		check(SaveData.from_dict(d, false).data == null, "accepted Rested %s" % [bad])
	check(SaveData.CHARACTER_FIELDS.has("rested"), "Rested stays with the world, not the character")
	var home := SaveData.new()
	home.carry_character(s)
	s.rested[0] = 1.0
	check(home.rested == [250.5, 3], "a carried Rested is still shared with the other save: %s" % [home.rested])
