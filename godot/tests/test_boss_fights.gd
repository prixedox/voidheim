extends TestCase
## v12: boss fights in phases (Bosses.FIGHTS), their specials and the arena.


func test_every_boss_fights_in_phases_that_harden() -> void:
	for boss: String in Bosses.DEFS:
		check(Bosses.FIGHTS.has(boss), "%s has no fight" % boss)
		var phases: Array = Bosses.FIGHTS[boss].phases
		check(phases.size() >= 2 and phases.size() <= 3, "%s fights in %d phases" % [boss, phases.size()])
		check(float(phases[0].below) == 1.0, "%s's first phase doesn't start at full health" % boss)
		for i in range(1, phases.size()):
			check(float(phases[i].below) < float(phases[i - 1].below), "%s's phases aren't in falling order" % boss)
			check(float(phases[i].every) < float(phases[i - 1].every), "%s's phase %d throws specials no more often" % [boss, i])
			check(float(phases[i].speed) >= float(phases[i - 1].speed), "%s slows in phase %d" % [boss, i])
			check(String(phases[i].line) != "", "%s turns to phase %d without a word" % [boss, i])
		for p: Dictionary in phases:
			for s: String in p.specials:
				check(Bosses.SPECIALS.has(s), "%s throws an unknown special %s" % [boss, s])
		check(String(Bosses.FIGHTS[boss].rite) != "", "%s has no rite" % boss)


func test_phase_follows_health() -> void:
	check(Bosses.phase("queen", 1.0) == 0, "full health isn't phase 0")
	check(Bosses.phase("queen", 0.61) == 0, "61% is past the first mark")
	check(Bosses.phase("queen", 0.6) == 1, "60% isn't the queen's second phase")
	check(Bosses.phase("queen", 0.1) == 2, "10% isn't the queen's last phase")
	check(Bosses.phase("rime_wyrm", 0.0) == Bosses.phase_count("rime_wyrm") - 1, "the wyrm's last phase isn't its last")


func test_specials_scale_with_power_and_phase_hardens_the_def() -> void:
	var q := Bosses.attack("queen", "slam")
	var c := Bosses.attack("hulk_core", "slam")
	check(float(c.damage) > float(q.damage), "the Belt's boss hits no harder than the first")
	check(float(Bosses.SPECIALS.slam.damage) == 45.0, "attack() changed the table")
	var def: Dictionary = Creatures.DEFS["queen"]
	var hard := Bosses.phase_def("queen", def, 2)
	check(float(hard.speed) > float(def.speed) and float(hard.windup) < float(def.windup), "phase 3 isn't faster")
	check(float(def.speed) == float(Creatures.DEFS["queen"].speed), "phase_def changed the creature table")
	for roll: float in [0.0, 0.5, 0.999]:
		check(Bosses.SPECIALS.has(Bosses.special("ember_titan", 2, roll)), "roll %s picked nothing" % roll)


## v14 PT14: a phase hardens a boss, but never past the wind-up floor bosses keep: the Rift Queen's last phase
## wound up her strike in 0.8 s.
func test_no_phase_winds_up_under_the_boss_floor() -> void:
	for boss: String in Bosses.FIGHTS:
		for ph in Bosses.phase_count(boss):
			var d := Bosses.phase_def(boss, Creatures.DEFS[boss], ph)
			check(float(d.windup) >= Creatures.MIN_BOSS_WINDUP, "%s winds up in %.2f s in phase %d" % [boss, d.windup, ph + 1])


func test_shapes_rings_lanes_fans_and_the_arena() -> void:
	check(Bosses.in_ring(Vector2.ZERO, 5.0, Vector2(3, 4)), "the rim isn't inside")
	check(not Bosses.in_ring(Vector2.ZERO, 5.0, Vector2(4, 4)), "outside the ring counted")
	var dir := Vector2(0, 1)
	check(Bosses.in_lane(Vector2.ZERO, dir, 20.0, 3.0, Vector2(1.0, 10.0)), "inside the lane missed")
	check(not Bosses.in_lane(Vector2.ZERO, dir, 20.0, 3.0, Vector2(2.0, 10.0)), "beside the lane counted")
	check(not Bosses.in_lane(Vector2.ZERO, dir, 20.0, 3.0, Vector2(0.0, -1.0)), "behind the lane counted")
	var fan := Bosses.fan(dir, 5, 1.0)
	check(fan.size() == 5 and fan[2].is_equal_approx(dir), "the fan's middle isn't straight on")
	check(is_equal_approx(fan[0].angle_to(fan[4]), -1.0) or is_equal_approx(fan[0].angle_to(fan[4]), 1.0), "the fan isn't its spread wide")
	check(not Bosses.outside(Vector2.ZERO, Vector2(Bosses.ARENA - 1.0, 0)), "inside the arena counted out")
	check(Bosses.outside(Vector2.ZERO, Vector2(Bosses.ARENA + 1.0, 0)), "outside the arena counted in")


func test_the_fight_has_its_drums_and_roar() -> void:
	check(VoidSynth.LOOPS.has("war_drums") and VoidSynth.NAMES.has("war_drums"), "no war drums loop")
	check(VoidSynth.NAMES.has("boss_roar"), "no boss roar")
	check(VoidSynth.make("war_drums").size() > 0, "the drums are silent")
