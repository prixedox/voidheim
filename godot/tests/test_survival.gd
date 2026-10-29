extends TestCase


func test_inventory_add_pay_weight() -> void:
	var inv := Inventory.add({}, "iron_ore", 3)
	inv = Inventory.add(inv, "stone", 2)
	check(Inventory.count(inv, "iron_ore") == 3, "add")
	check_near(Inventory.total_weight(inv), 3 * 2.0 + 2 * 1.0, 0.001, "weight")
	check(Inventory.pay(inv, {"iron_ore": 4}) == null, "paid more than held")
	var paid: Dictionary = Inventory.pay(inv, {"iron_ore": 3, "stone": 1})
	check(not paid.has("iron_ore") and Inventory.count(paid, "stone") == 1, "pay leaves %s" % [paid])
	check(Inventory.count(inv, "iron_ore") == 3, "pay changed its input")


func test_oxygen_drains_and_suffocates() -> void:
	var v := Vitals.new()
	v = v.step({"dt": 10.0, "breathable": false})
	check_near(v.oxygen, 100.0 - Vitals.O2_DRAIN * 10.0, 0.001, "drain")
	v.oxygen = 0.0
	var before := v.health
	v = v.step({"dt": 2.0})
	check_near(v.health, before - Vitals.SUFFOCATION_DPS * 2.0, 0.001, "suffocation")


func test_breathable_air_refills_and_heals() -> void:
	var v := Vitals.new()
	v.oxygen = 10.0
	v.health = 50.0
	v = v.step({"dt": 1.0, "breathable": true})
	check_near(v.oxygen, 35.0, 0.001, "refill")
	check_near(v.health, 53.0, 0.001, "shelter regen")


func test_sprint_spends_stamina() -> void:
	var v := Vitals.new()
	v = v.step({"dt": 2.0, "sprinting": true})
	check_near(v.stamina, 100.0 - Vitals.STAMINA_SPRINT_DRAIN * 2.0, 0.001, "sprint")
	check(v.spend_stamina(500.0) == null, "spent stamina it didn't have")
