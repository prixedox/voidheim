extends TestCase


## The Beacon is paid phase by phase like the milestones, shows a part per phase, and lighting it is the
## last goal, after its drawings.
func test_phases_are_paid_in_turn() -> void:
	check(Beacon.PHASES.size() == 4 and not Beacon.lit(3) and Beacon.lit(4), "phases or lit wrong")
	check(Array(Beacon.parts(0)) == [Beacon.SITE], "a fresh site shows %s" % [Beacon.parts(0)])
	check(Beacon.parts(4).size() == 5 and Beacon.parts(9).size() == 5, "parts past the end")
	var done := 0
	var paid := {}
	for i in Beacon.PHASES.size():
		var cost: Dictionary = Beacon.PHASES[i].cost
		check(Milestones.remaining(done, paid, Beacon.PHASES) == cost, "phase %d asks %s" % [i, Milestones.remaining(done, paid, Beacon.PHASES)])
		var offer := cost.duplicate()
		offer["stone"] = 50
		var half := {}
		for id: String in cost:
			half[id] = int(cost[id]) / 2
		check(Milestones.takes(done, paid, offer, Beacon.PHASES) == cost, "phase %d took what it doesn't need" % i)
		var st := Milestones.deliver(done, paid, half, Beacon.PHASES)
		check(int(st.done) == done, "half a phase finished it")
		st = Milestones.deliver(done, st.paid, Milestones.remaining(done, st.paid, Beacon.PHASES), Beacon.PHASES)
		check(int(st.done) == done + 1 and (st.paid as Dictionary).is_empty(), "the rest didn't finish phase %d" % i)
		done = st.done
		paid = st.paid
	check(Milestones.remaining(done, paid, Beacon.PHASES).is_empty(), "something left after the last phase")
	# The milestones' own ladder is untouched by the Beacon's.
	check(Milestones.remaining(0, {}) == Milestones.TIERS[0].cost, "milestones changed")


func test_goal_and_piece() -> void:
	var at := Goals.index("beacon")
	check(at == Goals.index("records") + 1 and at == Goals.LIST.size() - 1, "lighting the Beacon isn't the last goal, after the drawings")
	check(not Goals.met(at, {"inventory": {}, "built": {}, "beacon": 3}) and Goals.met(at, {"inventory": {}, "built": {}, "beacon": 4}), "beacon goal wrong")
	var piece: Dictionary = VoidBuild.PIECES.beacon
	check(piece.body == "outhold" and piece.goal == Beacon.OPENED_BY, "the Beacon isn't Outhold's, opened by its drawings")
	check(Factory.MACHINES.has("beacon"), "no factory entry")
	for ph: Dictionary in Beacon.PHASES:
		check(Items.exists(ph.part) == false, "a part name is an item")
	check(Recipes.DEFS.has("titanium_alloy") and Factory.MACHINES.foundry.recipes.has("titanium_alloy"), "titanium alloy isn't made at a foundry")
	check(Recipes.DEFS.has("supercomputer") and Factory.MACHINES.manufacturer.recipes.has("supercomputer"), "supercomputers aren't made by a manufacturer")


## Saves keep the Beacon's progress; an old save starts it at zero; a bad one is refused.
func test_save() -> void:
	var s := SaveData.new()
	s.beacon = 2
	s.beacon_paid = {"supercomputer": 3}
	var back := SaveData.parse(s.to_json())
	check(back.error == "" and back.data.beacon == 2 and back.data.beacon_paid == {"supercomputer": 3}, "beacon didn't round-trip: %s" % back.error)
	var d: Dictionary = JSON.parse_string(s.to_json())
	d.erase("beacon")
	d.erase("beacon_paid")
	back = SaveData.parse(JSON.stringify(d))
	check(back.error == "" and back.data.beacon == 0, "an old save without the Beacon didn't load at 0")
	d.beacon = 9
	check(SaveData.parse(JSON.stringify(d)).error != "", "beacon 9 loaded")
	d.beacon = 0
	d.beacon_paid = {"stone": 5}
	check(SaveData.parse(JSON.stringify(d)).error != "", "paid stone toward the Beacon loaded")
