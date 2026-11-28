extends TestCase


## The hardest bolt carried is fired; a bolt drops with distance; casters and bolts can be made.
func test_ranged() -> void:
	check(Ranged.best_bolt({}) == "", "fired a bolt from an empty pack")
	check(Ranged.best_bolt({"iron_bolt": 3}) == "iron_bolt", "iron bolt not picked")
	check(Ranged.best_bolt({"iron_bolt": 3, "titanium_bolt": 1}) == "titanium_bolt", "weaker bolt picked")
	var at := Ranged.flight(Vector3.ZERO, Vector3.FORWARD, 1.0)
	check(is_equal_approx(at.z, -Ranged.SPEED) and is_equal_approx(at.y, -0.5 * Ranged.GRAVITY), "flight wrong: %s" % at)
	for id: String in ["bolt_caster", "rail_caster"]:
		check(Gear.DEFS[id].slot == "ranged" and Recipes.DEFS.has(id), "%s isn't a craftable caster" % id)
	for id: String in Ranged.BOLTS:
		check(Items.exists(id) and Recipes.DEFS.has(id), "%s can't be made" % id)
