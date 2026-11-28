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
