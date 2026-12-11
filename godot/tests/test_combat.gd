extends TestCase


func test_armor_curve() -> void:
	check_near(VoidCombat.apply_armor(50.0, 10.0), 40.0, 0.001, "flat against big hits")
	check_near(VoidCombat.apply_armor(10.0, 10.0), 2.5, 0.001, "quadratic against small hits")
	check_near(VoidCombat.apply_armor(10.0, 0.0), 10.0, 0.001, "no armour")


func test_block_parry_and_guard_break() -> void:
	var base := {"blocking": true, "stamina": 100.0, "block_power": 10.0, "armor": 0.0}
	var blocked := VoidCombat.incoming(30.0, base)
	check(blocked.outcome == VoidCombat.Outcome.BLOCKED and float(blocked.damage) < 30.0, "block: %s" % [blocked])
	var parry := base.duplicate()
	parry.parrying = true
	var parried := VoidCombat.incoming(15.0, parry)
	check(parried.outcome == VoidCombat.Outcome.PARRIED and float(parried.damage) == 0.0, "parry: %s" % [parried])
	var tired := base.duplicate()
	tired.stamina = 5.0
	var broke := VoidCombat.incoming(30.0, tired)
	check(broke.outcome == VoidCombat.Outcome.GUARD_BREAK and float(broke.damage) == 30.0, "guard break: %s" % [broke])
	check(VoidCombat.incoming(30.0, {"dodging": true}).damage == 0.0, "dodge")


func test_every_region_has_something_to_fight_and_drops_exist() -> void:
	for region: int in TerrainGen.Region.values():
		check(not Creatures.for_region(region, false).is_empty(), "nothing by day in region %d" % region)
	for kind: String in Creatures.DEFS:
		for item: String in Creatures.DEFS[kind].drops:
			check(Items.exists(item), "%s drops unknown %s" % [kind, item])
	check(not Creatures.for_region(TerrainGen.Region.BASALT, false).has("night_crawler"), "night creature by day")


## Fairness: every strike gives time to see it coming, bosses more.
func test_every_strike_winds_up_long_enough_to_react() -> void:
	for kind: String in Creatures.DEFS:
		var d: Dictionary = Creatures.DEFS[kind]
		if d.get("passive", false):
			continue
		var least := Creatures.MIN_BOSS_WINDUP if d.get("boss", false) else Creatures.MIN_WINDUP
		check(float(d.windup) >= least, "%s winds up only %s s" % [kind, d.windup])


func test_a_strike_lands_in_front_within_reach_only() -> void:
	var d: Dictionary = Creatures.DEFS.crawler
	var ahead := Vector3(0, 0, 1)
	check(Creatures.strike_lands(d, Vector3(0, 0, 1.5), ahead), "missed straight ahead in reach")
	check(not Creatures.strike_lands(d, Vector3(0, 0, -1.0), ahead), "hit behind")
	check(not Creatures.strike_lands(d, Vector3(0, 0, float(d.reach) * Creatures.STRIKE_REACH + 0.1), ahead), "hit past its reach")
	check(not Creatures.strike_lands(d, Vector3(1.0, 0, 0.1), ahead), "hit beside, outside the cone")


func test_a_dodge_goes_where_you_steer_or_back() -> void:
	check(VoidCombat.dodge_direction(Vector2(1, 0)) == Vector2(1, 0), "steering right dodged %s" % VoidCombat.dodge_direction(Vector2(1, 0)))
	check(VoidCombat.dodge_direction(Vector2.ZERO) == Vector2(0, 1), "standing still dodged %s, not back" % VoidCombat.dodge_direction(Vector2.ZERO))


func test_a_dodge_guards_only_at_its_start() -> void:
	check(VoidCombat.dodge_guards(0.1), "not guarded early in the dodge")
	check(not VoidCombat.dodge_guards(VoidCombat.DODGE_GUARD + 0.01), "still guarded after the window")
	check(VoidCombat.incoming(40.0, {"dodging": true}).outcome == VoidCombat.Outcome.DODGED, "a blow during a dodge landed")


func test_small_things_fly_and_bosses_barely_budge() -> void:
	var crawler := VoidCombat.knockback(20.0, float(Creatures.DEFS.crawler.size))
	var queen := VoidCombat.knockback(20.0, float(Creatures.DEFS.queen.size))
	check(crawler > 3.0 and queen < 1.0, "20 damage shoves a crawler %.1f m/s, the queen %.1f" % [crawler, queen])
	check(VoidCombat.knockback(1000.0, 0.5) <= 8.0, "a huge blow shoves without limit")


func test_falls_hurt_past_a_safe_speed() -> void:
	check(VoidCombat.fall_damage(FootMotor.JUMP_SPEED) == 0.0, "a jump's landing hurts")
	var ten := VoidCombat.fall_damage(sqrt(2.0 * FootMotor.GRAVITY * 10.0))
	var twenty := VoidCombat.fall_damage(sqrt(2.0 * FootMotor.GRAVITY * 20.0))
	check(ten > 40.0 and ten < 100.0, "a 10 m drop costs %.0f" % ten)
	check(twenty >= 100.0, "a 20 m drop costs only %.0f" % twenty)


func test_stepping_out_over_a_drop_is_warned_of() -> void:
	var g := FootMotor.GRAVITY
	# A landed ship's exit (PT9: 2.3 m over the ground) is safe; standing in the ground is too.
	check(VoidCombat.drop_warning(2.3, g, 100.0) == "", "a landed ship's step down warned")
	check(VoidCombat.drop_warning(-1.0, g, 100.0) == "", "an exit below the ground warned")
	var hurt := VoidCombat.drop_warning(5.0, g, 100.0)
	check(hurt.contains("5 m") and hurt.contains("hurt"), "a 5 m drop: %s" % hurt)
	# PT9 stepped out hovering 36 m up and died: that one says so.
	check(VoidCombat.drop_warning(36.0, g, 100.0).contains("kill you"), "a 36 m drop isn't called deadly")
	check(VoidCombat.drop_warning(5.0, g, 10.0).contains("kill you"), "a hurt drop for a pilot near death isn't called deadly")
	# The warning follows how hard blows land: none where a fall costs nothing.
	check(VoidCombat.drop_warning(6.0, g, 100.0, 0.0) == "", "a drop that costs nothing at this hardship warned")
	# A lighter world's gravity makes the same drop softer.
	check(VoidCombat.drop_warning(5.0, g * 0.3, 100.0) == "", "5 m at a third of the gravity warned")


func test_heavy_blows_get_through_plates_and_stagger() -> void:
	var plates := float(Creatures.DEFS.stalker.armor)
	var blade := float(Gear.DEFS.iron_blade.damage)
	var light := VoidCombat.blow(blade, 1.0, plates)
	var heavy := VoidCombat.blow(blade * VoidCombat.HEAVY_DAMAGE, VoidCombat.HEAVY_STAGGER, plates)
	check(float(heavy.damage) > float(light.damage) * VoidCombat.HEAVY_DAMAGE, "plates blunt a heavy blow as much as a light one: %s vs %s" % [heavy, light])
	check(float(heavy.stagger) >= float(Creatures.DEFS.stalker.stagger), "a heavy blade blow doesn't stagger a stalker: %s" % [heavy])
	check(float(light.stagger) * 3.0 < float(Creatures.DEFS.stalker.stagger), "three light blows stagger a stalker: %s" % [light])
	var bare := VoidCombat.blow(blade, 1.0, 0.0)
	check(float(bare.damage) == blade and float(bare.stagger) == blade, "an unplated crawler took %s" % [bare])
	check(VoidCombat.HEAVY_STAMINA * 0.5 > SWING_STAMINA, "a heavy blow costs barely more than a light one")


## Player.SWING_STAMINA, copied: the pure suite can't load Player, which needs the Controls autoload.
const SWING_STAMINA := 6.0


func test_lock_picks_what_you_look_at() -> void:
	var me := Vector3.ZERO
	var ahead := Vector3(0, 0, -1)
	var targets := [Vector3(0, 0, 8), Vector3(6, 0, -6), Vector3(0.5, 0, -10), Vector3(0, 0, -30)]
	check(VoidCombat.lock_pick(me, ahead, targets) == 2, "picked %d, not the one straight ahead" % VoidCombat.lock_pick(me, ahead, targets))
	check(VoidCombat.lock_pick(me, ahead, [Vector3(0, 0, 8), Vector3(0, 0, -30)]) == -1, "locked onto something behind or too far")
	check(VoidCombat.lock_pick(me, ahead, []) == -1, "locked onto nothing")
	var yaw := VoidCombat.yaw_toward(me, Vector3(5, 0, -5))
	var forward := Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
	check(forward.distance_to(Vector3(1, 0, -1).normalized()) < 0.001, "yaw %.2f looks along %s" % [yaw, forward])


func test_light_combo_chains_three_steps_then_restarts() -> void:
	check(VoidCombat.combo_next(-1, 0.0) == 0, "the first swing isn't step 0")
	check(VoidCombat.combo_next(0, 0.6) == 1, "a quick second press doesn't back-swing")
	check(VoidCombat.combo_next(1, 0.6) == 2, "a quick third press doesn't chop")
	check(VoidCombat.combo_next(2, 0.6) == 0, "the chain doesn't end after the chop")
	check(VoidCombat.combo_next(1, VoidCombat.COMBO_GAP + 0.1) == 0, "a late press still chains")


func test_the_chop_hits_hardest_and_recovers_slowest() -> void:
	check(VoidCombat.COMBO_DAMAGE[2] > VoidCombat.COMBO_DAMAGE[0], "the chop hits no harder")
	check(VoidCombat.COMBO_COOLDOWN[2] > VoidCombat.COMBO_COOLDOWN[1], "the chop recovers no slower")
	check(VoidCombat.COMBO_DAMAGE[2] < VoidCombat.HEAVY_DAMAGE, "a combo chop out-hits a heavy swing")
