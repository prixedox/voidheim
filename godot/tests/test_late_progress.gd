extends TestCase
## The late parts (v11 J10) in the progression: milestones 9-11 and every Beacon phase ask for them,
## tier 11 opens the plasma thruster and fusion reactor, and the pacing model climbs to gear tier 6.

const PARTS: Array[String] = ["insulated_cable", "servo", "sensor", "capacitor", "ballistic_plate", "ai_core", "plasma_nozzle"]


func test_every_late_part_is_asked_for() -> void:
	var asked := {}
	for t: Dictionary in Milestones.TIERS.slice(8):
		asked.merge(t.cost)
	for ph: Dictionary in Beacon.PHASES:
		asked.merge(ph.cost)
		var late := (ph.cost as Dictionary).keys().filter(func(id: String) -> bool: return PARTS.has(id))
		check(not late.is_empty(), "Beacon phase %s takes no late part" % ph.name)
	for id in PARTS:
		check(asked.has(id), "no late milestone or Beacon phase asks for %s" % id)


func test_tier_eleven_opens_the_late_drive() -> void:
	check(Milestones.TIERS.size() >= 11, "%d milestone tiers" % Milestones.TIERS.size())
	for kind: String in ["plasma_thruster", "fusion_reactor"]:
		check(Milestones.ship_tier_of(kind) == 11, "%s opens at tier %d" % [kind, Milestones.ship_tier_of(kind)])
	check(Milestones.ship_tier_of("ion_thruster") == 0 and Milestones.ship_tier_of("reactor") == 0, "an early block is gated")
	# Ship blocks and pieces are gated apart: a "battery" piece (tier 1) is not the ship's battery.
	check(Milestones.ship_tier_of("battery") == 0, "the ship battery took the piece's tier")
	var seen := {}
	for t: Dictionary in Milestones.TIERS:
		for kind: String in t.get("ships", []):
			check(Ship.BLOCKS.has(kind) and not seen.has(kind), "tier %s opens bad or repeated block %s" % [t.name, kind])
			seen[kind] = true
	check(Array(Milestones.opens(Milestones.TIERS[10])) == ["ship Plasma Thruster", "ship Fusion Reactor"], "opens %s" % [Milestones.opens(Milestones.TIERS[10])])


## A save finished at the old last tier (10) loads and has tier 11 to do; one part-way into tier 9 or 10
## keeps what it paid and is asked only the new parts on top.
func test_old_saves_carry_on() -> void:
	var s := SaveData.new()
	s.milestone = 10
	var back: Dictionary = SaveData.from_dict(JSON.parse_string(s.to_json()), false)
	check(back.error == "" and back.data.milestone == 10, "a save at tier 10: %s" % back.error)
	check(Milestones.remaining(10, {}) == Milestones.TIERS[10].cost, "tier 11 isn't next")
	# Everything for tier 9 but its cable handed in (costs read from the table: the pacing rounds tune them).
	var cost: Dictionary = Milestones.TIERS[8].cost
	var paid := cost.duplicate()
	paid.erase("insulated_cable")
	check(Milestones.remaining(8, paid) == {"insulated_cable": cost.insulated_cable}, "tier 9 part-paid asks %s" % [Milestones.remaining(8, paid)])


func test_pacing_climbs_to_gear_six() -> void:
	var p := Pacing.run()
	check(p.blocked.is_empty(), "blocked: %s" % [p.blocked])
	check(p.drill_tier == 6, "the model ends with a tier-%d drill" % p.drill_tier)
	check(p.at("tier", "11") < p.at("gear", "6") and p.at("gear", "6") <= p.at("phase", "1"), "tier 11, gear 6 and the Beacon out of order")
	check(Pacing.FLEET.size() == Milestones.TIERS.size() + 1, "no fleet for every tier")
