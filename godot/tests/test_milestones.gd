extends TestCase


## Every unlock is a real piece, gated once, and never a terraforming machine (those go by stage).
func test_tiers_are_sound() -> void:
	var seen := {}
	for t: Dictionary in Milestones.TIERS:
		for id: String in t.cost:
			check(Items.exists(id), "tier %s costs unknown item %s" % [t.name, id])
		for kind: String in t.unlocks:
			check(VoidBuild.PIECES.has(kind), "tier %s opens unknown piece %s" % [t.name, kind])
			check(not seen.has(kind), "%s opened by two tiers" % kind)
			check(not Terraform.MACHINES.has(kind), "%s is a terraforming machine; gate it by stage" % kind)
			seen[kind] = true
	check(Milestones.open("belt", 0) and Milestones.open("terminal", 0), "the first factory isn't open from the start")
	check(not Milestones.open("assembler", 1) and Milestones.open("assembler", 2), "assembler gate wrong")


## Partial deliveries add up; the tier closes when all is in, and surplus is never taken.
func test_delivery() -> void:
	var st := {"done": 0, "paid": {}}
	check(Milestones.takes(0, {}, {"plate": 50, "stone": 9}) == {"plate": 20}, "took more than needed, or something not needed")
	st = Milestones.deliver(st.done, st.paid, {"plate": 20, "wire": 5})
	check(st.done == 0 and Milestones.remaining(0, st.paid) == {"wire": 15}, "partial delivery: %s" % [st])
	st = Milestones.deliver(st.done, st.paid, {"wire": 15})
	check(st.done == 1 and (st.paid as Dictionary).is_empty(), "tier didn't close: %s" % [st])
	check(Milestones.remaining(Milestones.TIERS.size(), {}).is_empty(), "past the last tier something remains")


## An old save keeps what it had built.
func test_implied_from_old_save() -> void:
	check(Milestones.implied(["belt", "miner"]) == 0, "first factory implied a tier")
	check(Milestones.implied(["belt", "landing_pad", "splitter"]) == Milestones.tier_of("landing_pad"), "landing pad didn't imply its tier")


## The save keeps tiers and part payments, refuses overpayment, and an old save without the fields counts
## its built machines.
func test_save_round_trip() -> void:
	var s := SaveData.new()
	s.milestone = 1
	s.milestone_paid = {"plate": 7}
	var back: Dictionary = SaveData.from_dict(JSON.parse_string(s.to_json()), false)
	check(back.error == "" and back.data.milestone == 1 and back.data.milestone_paid == {"plate": 7}, "round trip: %s" % back.error)
	var d: Dictionary = JSON.parse_string(s.to_json())
	d.milestone_paid = {"plate": 999}
	check(SaveData.from_dict(d, false).error != "", "overpaid milestone accepted")
	d.erase("milestone")
	d.erase("milestone_paid")
	d.pieces = {"fac:1:1": {"kind": "assembler", "y": 0.0, "dir": 0.0}}
	var old: Dictionary = SaveData.from_dict(d, false)
	check(old.error == "" and old.data.milestone == Milestones.tier_of("assembler"), "old save with an assembler: %s %s" % [old.error, old.data.milestone if old.data else -1])
