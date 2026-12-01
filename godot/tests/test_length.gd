extends TestCase
## v11 Length: milestones 12 (Composite Arms) and 13 (Late Hulls) put tier-6 gear and the last four late
## ship blocks on the ladder, boards, plastic and supercomputers are asked for in bulk (also through
## control units and hull casings), and the pacing model climbs both tiers before the Beacon.

const GEAR: Array[String] = ["composite_drill", "composite_blade", "composite_shield", "composite_suit", "plasma_caster"]
const BLOCKS: Array[String] = ["composite_armor", "servo_gyro", "supercapacitor", "reinforced_cargo"]


func test_tier_six_gear_and_late_blocks_are_gated() -> void:
	check(Milestones.TIERS.size() == 13, "%d milestone tiers" % Milestones.TIERS.size())
	for id in GEAR:
		check(Recipes.DEFS.has(id) and Milestones.recipe_tier_of(id) == 12, "%s opens at tier %d" % [id, Milestones.recipe_tier_of(id)])
	for kind in BLOCKS:
		check(Milestones.ship_tier_of(kind) == 13, "%s opens at tier %d" % [kind, Milestones.ship_tier_of(kind)])
	check(Milestones.recipe_tier_of("plate") == 0 and Milestones.recipe_tier_of("titanium_blade") == 0, "an early recipe is gated")
	var seen := {}
	for t: Dictionary in Milestones.TIERS:
		for id: String in t.get("recipes", []):
			check(Recipes.DEFS.has(id) and not seen.has(id), "tier %s opens bad or repeated recipe %s" % [t.name, id])
			seen[id] = true
	check(Milestones.opens(Milestones.TIERS[11]).size() == GEAR.size(), "tier 12 opens %s" % [Milestones.opens(Milestones.TIERS[11])])


func test_the_packagers_goods_are_asked_for_in_bulk() -> void:
	var asked := {}
	for t: Dictionary in Milestones.TIERS.slice(11) + Beacon.PHASES:
		for id: String in t.cost:
			asked[id] = int(asked.get(id, 0)) + int(t.cost[id])
	for id: String in ["board", "plastic", "supercomputer", "control_unit", "hull_casing"]:
		check(int(asked.get(id, 0)) >= 30, "only %d %s asked late" % [int(asked.get(id, 0)), id])
	for id: String in ["control_unit", "hull_casing"]:
		check(Items.DEFS.has(id) and Recipes.DEFS.has(id), "%s has no item or recipe" % id)
		check(Factory.MACHINES.manufacturer.recipes.has(id), "the manufacturer doesn't make %s" % id)
		check(Recipes.DEFS[id].in.has("board") and Recipes.DEFS[id].in.has("plastic"), "%s doesn't take boards and plastic" % id)


func test_a_save_at_tier_eleven_has_two_more_to_do() -> void:
	var s := SaveData.new()
	s.milestone = 11
	var back: Dictionary = SaveData.from_dict(JSON.parse_string(s.to_json()), false)
	check(back.error == "" and back.data.milestone == 11, "a save at tier 11: %s" % back.error)
	check(Milestones.remaining(11, {}) == Milestones.TIERS[11].cost, "tier 12 isn't next")


func test_pacing_climbs_the_new_tiers_before_the_beacon() -> void:
	var p := Pacing.run()
	check(p.blocked.is_empty(), "blocked: %s" % [p.blocked])
	check(p.at("tier", "11") < p.at("tier", "12") and p.at("tier", "12") <= p.at("gear", "6"), "tier 12 isn't before gear 6")
	check(p.at("tier", "13") <= p.at("phase", "1"), "tier 13 isn't before the Beacon")
	check(Pacing.FLEET.size() == Milestones.TIERS.size() + 1, "no fleet for every tier")
