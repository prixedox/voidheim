extends TestCase


func test_three_different_meals_stack() -> void:
	var inv := {"ration": 2, "fish_fillet": 1, "ember_skewer": 1, "frost_broth": 1}
	var meals := {}
	var eaten: Array[String] = []
	for i in 4:
		var id := Food.pick(inv, meals)
		if id == "":
			break
		meals = Food.eat(meals, id)
		eaten.append(id)
	check(eaten.size() == Food.MAX_MEALS, "ate %s" % [eaten])
	check(eaten.size() == 3 and not eaten.has("ration"), "picked the weakest over better food: %s" % [eaten])
	var b := Food.bonus(meals)
	check(float(b.health) > float(Food.DEFS.ration.health), "meals didn't add up: %s" % [b])


func test_the_same_meal_isnt_eaten_twice() -> void:
	var meals := Food.eat({}, "ration")
	check(Food.pick({"ration": 5}, meals) == "", "ate a second ration while the first lasts")


func test_meals_wear_off() -> void:
	var meals := Food.eat({}, "ration")
	meals = Food.step(meals, 599.0)
	check(meals.has("ration"), "the ration wore off early")
	meals = Food.step(meals, 2.0)
	check(meals.is_empty(), "the ration never wore off")


func test_every_food_is_an_item_with_a_recipe() -> void:
	for id: String in Food.DEFS:
		check(Items.exists(id) and Recipes.DEFS.has(id), "food %s can't be made" % id)


func test_an_old_save_keeps_its_ration() -> void:
	var s := SaveData.new()
	var d: Dictionary = JSON.parse_string(s.to_json())
	d.erase("meals")
	d["fed"] = 300.0
	var back: SaveData = SaveData.parse(JSON.stringify(d)).data
	check(back != null and back.meals == {"ration": 300.0}, "an old save's meal was lost: %s" % [back.meals if back else null])
