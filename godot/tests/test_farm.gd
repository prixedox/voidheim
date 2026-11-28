extends TestCase


## Each crop's seed is an item found in the world, grows over time, and a harvest always gives a seed back.
func test_crops() -> void:
	var loot := {}
	for k: String in Points.LOOT:
		for id: String in Points.LOOT[k]:
			loot[id] = true
	for c: String in Farm.CROPS:
		var d: Dictionary = Farm.CROPS[c]
		check(Items.exists(c) and Items.exists(d.seed), "%s or its seed isn't an item" % c)
		check(Farm.crop_of(d.seed) == c, "%s's seed grows something else" % c)
		check(loot.has(d.seed), "%s's seed is found nowhere" % c)
		check(int(d.yield[d.seed][0]) >= 1, "%s can harvest without a seed back" % c)
		check(not Farm.ripe(c, 100.0, 100.0 + float(d.grow) * 0.5) and Farm.ripe(c, 100.0, 100.0 + float(d.grow)), "%s ripens at the wrong time" % c)
	check(Farm.harvest("lichen", "device:1:1", 5.0) == Farm.harvest("lichen", "device:1:1", 5.0), "two copies harvest differently")
	check(Farm.crop_of("stone") == "", "stone is a seed")


func test_planted_save() -> void:
	var s := SaveData.new()
	s.pieces = {"device:1:1": {"kind": "planter", "y": 0.0, "crop": "lichen", "since": 50.0}}
	var back: Dictionary = SaveData.from_dict(JSON.parse_string(s.to_json()), false)
	check(back.error == "" and back.data.pieces["device:1:1"].crop == "lichen", "crop lost: %s" % back.error)
	var d: Dictionary = JSON.parse_string(s.to_json())
	d.pieces["device:1:1"].kind = "table"
	check(SaveData.from_dict(d, false).error != "", "a table grows lichen")
