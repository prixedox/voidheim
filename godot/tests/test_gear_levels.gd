extends TestCase


## Levels raise damage and armour by their gain, wear slows, the cap holds, and costs grow per level.
func test_levels() -> void:
	var lv := {}
	check(Gear.level(lv, "iron_blade") == 1 and Gear.damage(lv, "iron_blade") == Gear.DEFS.iron_blade.damage, "level 1 isn't the plain blade")
	lv = Gear.upgraded(Gear.upgraded(Gear.upgraded(lv, "iron_blade"), "iron_blade"), "iron_blade")
	check(Gear.level(lv, "iron_blade") == Gear.MAX_LEVEL, "levels passed the cap: %s" % [lv])
	check(is_equal_approx(Gear.damage(lv, "iron_blade"), Gear.DEFS.iron_blade.damage * (1.0 + 2.0 * Gear.LEVEL_GAIN)), "level 3 damage %s" % Gear.damage(lv, "iron_blade"))
	check(Gear.armor({"hide_suit": 1}, {"hide_suit": 2}) > Gear.armor({"hide_suit": 1}), "an upgraded suit adds no armour")
	var plain: float = Gear.worn({}, "iron_blade").iron_blade
	var up: float = Gear.worn({}, "iron_blade", lv).iron_blade
	check(up > plain, "an upgraded blade wears as fast: %s vs %s" % [up, plain])
	var two := Gear.upgrade_cost("iron_blade", 2)
	var three := Gear.upgrade_cost("iron_blade", 3)
	check(int(three.iron_ingot) > int(two.iron_ingot), "level 3 costs no more than level 2")
	check(not Gear.upgrade_cost("hand_drill", 2).is_empty(), "the starting drill can't be upgraded")


func test_save_keeps_levels() -> void:
	var s := SaveData.new()
	s.levels = {"iron_blade": 3}
	var back: Dictionary = SaveData.from_dict(JSON.parse_string(s.to_json()), false)
	check(back.error == "" and back.data.levels == {"iron_blade": 3}, "levels lost: %s" % back.error)
	var d: Dictionary = JSON.parse_string(s.to_json())
	d.levels = {"iron_blade": 9}
	check(SaveData.from_dict(d, false).error != "", "level 9 accepted")
	check(SaveData.CHARACTER_FIELDS.has("levels"), "levels stay with the world, not the character")
