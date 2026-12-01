extends TestCase


## A sleeper breathes: the breath rises and falls within 0 … 1, slower out than in, once per SLEEP_BREATH.
func test_sleepers_breathe() -> void:
	var lo := 1.0
	var hi := 0.0
	for i in 100:
		var b := IdleMotion.breath(i * IdleMotion.SLEEP_BREATH / 100.0)
		lo = minf(lo, b)
		hi = maxf(hi, b)
	check(lo < 0.05 and hi > 0.95, "a breath doesn't fill and empty: %.2f … %.2f" % [lo, hi])
	check(is_equal_approx(IdleMotion.breath(1.0), IdleMotion.breath(1.0 + IdleMotion.SLEEP_BREATH)), "breaths don't repeat")


## A sleeper turns over now and then: on its back at first, then side to side by way of its back, never
## jumping, and two seeds turn different ways first.
func test_sleepers_turn_over() -> void:
	check(IdleMotion.sleep_roll(5.0, 0) == 0.0, "a sleeper rolls at once")
	var sides := {}
	var last := 0.0
	var t := 0.0
	while t < IdleMotion.TURN_EVERY * 6.0:
		var r := IdleMotion.sleep_roll(t, 0)
		check(absf(r - last) < 0.2, "a sleeper jumps from %.2f to %.2f at %.1f s" % [last, r, t])
		check(absf(r) <= IdleMotion.TURN_ROLL + 0.001, "a sleeper rolls past its side")
		sides[signf(snappedf(r, 0.01))] = true
		last = r
		t += 0.25
	check(sides.has(1.0) and sides.has(-1.0), "a sleeper never lies on both sides")
	for turn in 8:
		check(IdleMotion.side(turn, 0) != IdleMotion.side(turn + 1, 0) or IdleMotion.side(turn, 0) == 0, "the same side twice")
	check(IdleMotion.side(1, 0) == -IdleMotion.side(1, 1), "both seeds turn the same way first")


## A floater leans into its drift, no more than FLOAT_LEAN beyond its sway, and sways when still.
func test_floaters_lean_into_drift() -> void:
	var still := IdleMotion.float_pose(2.0, 0.0)
	var ahead := IdleMotion.float_pose(2.0, 4.0)
	var back := IdleMotion.float_pose(2.0, -4.0)
	check(ahead.pitch > still.pitch and back.pitch < still.pitch, "drift doesn't lean the body")
	check(IdleMotion.float_pose(2.0, 100.0).pitch <= IdleMotion.FLOAT_LEAN + IdleMotion.FLOAT_SWAY, "a fast drift tips it over")
	check(absf(IdleMotion.float_pose(0.0, 0.0).roll - IdleMotion.float_pose(3.0, 0.0).roll) > 0.01, "a floater doesn't sway")


## A flame flickers about full brightness, never out and never doubled.
func test_flames_flicker() -> void:
	var seen := {}
	for i in 200:
		var f := IdleMotion.flicker(i * 0.013)
		check(f >= 0.7 and f <= 1.3, "flicker out of range: %.2f" % f)
		seen[snappedf(f, 0.05)] = true
	check(seen.size() > 5, "the flame burns even")
