extends TestCase


func test_trauma_stacks_to_a_limit_and_wears_off() -> void:
	var t := Hardship.none()
	for i in 5:
		t = Hardship.after_death(t, "frontier")
	check(int(t.stacks) == Hardship.TRAUMA_MAX and is_equal_approx(float(t.left), Hardship.TRAUMA_SECONDS), "five falls left %s" % [t])
	check(Hardship.max_scale(t) < 0.6, "three stacks leave %.2f of max health" % Hardship.max_scale(t))
	t = Hardship.step(t, 100.0)
	check(int(t.stacks) == Hardship.TRAUMA_MAX, "trauma faded early: %s" % [t])
	t = Hardship.step(t, Hardship.TRAUMA_SECONDS)
	check(t == Hardship.none() and Hardship.max_scale(t) == 1.0, "trauma never wore off: %s" % [t])


func test_pioneer_wakes_whole_and_ironman_hurts_more() -> void:
	check(Hardship.after_death(Hardship.none(), "pioneer") == Hardship.none(), "pioneer woke traumatised")
	check(not Hardship.MODES.pioneer.drops and Hardship.MODES.frontier.drops, "who drops the pack")
	check(float(Hardship.MODES.ironman.damage) > float(Hardship.MODES.frontier.damage) and float(Hardship.MODES.frontier.damage) > float(Hardship.MODES.pioneer.damage), "damage order")
	check(Hardship.MODES.ironman.takes_old_pack and not Hardship.MODES.frontier.takes_old_pack, "who loses an old pack")
	for mode: String in Hardship.ORDER:
		check(Hardship.MODES.has(mode), "order names unknown mode %s" % mode)


func test_saved_trauma_is_checked() -> void:
	check(Hardship.valid_trauma({"stacks": 2.0, "left": 120.0}), "refused good trauma")
	for bad: Variant in [null, {}, {"stacks": 9, "left": 1.0}, {"stacks": 1.5, "left": 1.0}, {"stacks": 1, "left": -1.0}, {"stacks": "1", "left": 1.0}]:
		check(not Hardship.valid_trauma(bad), "accepted trauma %s" % [bad])


func test_a_refund_gives_back_what_was_paid_on_every_preset() -> void:
	# v14 N1: ship blocks paid and refunded both at the world's scale, so neither Relaxed (pay 0.75, back 1)
	# could make blocks out of nothing nor Hard lose on every rebuild.
	for preset: String in Hardship.PRESETS:
		var mult := float(Hardship.tune(Hardship.PRESETS[preset].mode, Hardship.PRESETS[preset].tuning).costs)
		for kind: String in Ship.BLOCKS:
			var cost := Hardship.scale_cost(Ship.BLOCKS[kind].cost, mult)
			var pack := Inventory.merge({}, cost)
			var paid: Variant = Inventory.pay(pack, cost)
			check(paid != null, "%s: can't pay a %s with exactly its cost" % [preset, kind])
			var back := Inventory.merge(paid, cost)
			check(back == pack, "%s: a %s paid and refunded leaves %s, not %s" % [preset, kind, back, pack])


func test_creative_flight_sinks_without_jump() -> void:
	# v14 Y4: up on jump, down on sink alone (a pad's B) or on jump with sprint, hang on neither.
	check(Hardship.creative_lift(true, false, false) == 1, "jump doesn't climb")
	check(Hardship.creative_lift(true, true, false) == -1, "jump with sprint doesn't sink")
	check(Hardship.creative_lift(false, false, true) == -1, "sink alone doesn't sink")
	check(Hardship.creative_lift(false, true, false) == 0, "sprint alone flies")
	check(Hardship.creative_lift(false, false, false) == 0, "nothing held flies")
