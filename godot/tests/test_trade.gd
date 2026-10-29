extends TestCase


func test_sell_and_buy() -> void:
	var inv: Dictionary = Trade.sell({"uranium_ore": 4}, "uranium_ore", 4)
	check(Inventory.count(inv, "credits") == 100 and Inventory.count(inv, "uranium_ore") == 0, "sold: %s" % [inv])
	var got: Variant = Trade.buy(inv, "circuit", 2)
	check(got != null and Inventory.count(got, "circuit") == 2 and Inventory.count(got, "credits") == 100 - 72, "bought: %s" % [got])
	check(Trade.buy({"credits": 10}, "fuel_rod", 1) == null, "bought without enough credits")
	check(Trade.sell({"stone": 1}, "stone", 2) == null, "sold more than held")
	check(Trade.buy({"credits": 9999}, "queen_gland", 1) == null, "bought a boss drop")


func test_priced_goods_exist_and_rare_pay_more() -> void:
	for id: String in Trade.PRICES:
		check(Items.exists(id), "priced unknown %s" % id)
	for id: String in Trade.STOCK:
		check(Trade.PRICES.has(id), "stocked %s has no price" % id)
	check(Trade.PRICES.uranium_ore > Trade.PRICES.iron_ore * 5, "other-world goods don't pay")
