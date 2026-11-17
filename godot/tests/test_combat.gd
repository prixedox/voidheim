extends TestCase


func test_armor_curve() -> void:
	check_near(Combat.apply_armor(50.0, 10.0), 40.0, 0.001, "flat against big hits")
	check_near(Combat.apply_armor(10.0, 10.0), 2.5, 0.001, "quadratic against small hits")
	check_near(Combat.apply_armor(10.0, 0.0), 10.0, 0.001, "no armour")


func test_block_parry_and_guard_break() -> void:
	var base := {"blocking": true, "stamina": 100.0, "block_power": 10.0, "armor": 0.0}
	var blocked := Combat.incoming(30.0, base)
	check(blocked.outcome == Combat.Outcome.BLOCKED and float(blocked.damage) < 30.0, "block: %s" % [blocked])
	var parry := base.duplicate()
	parry.parrying = true
	var parried := Combat.incoming(15.0, parry)
	check(parried.outcome == Combat.Outcome.PARRIED and float(parried.damage) == 0.0, "parry: %s" % [parried])
	var tired := base.duplicate()
	tired.stamina = 5.0
	var broke := Combat.incoming(30.0, tired)
	check(broke.outcome == Combat.Outcome.GUARD_BREAK and float(broke.damage) == 30.0, "guard break: %s" % [broke])
	check(Combat.incoming(30.0, {"dodging": true}).damage == 0.0, "dodge")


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
	check(Combat.dodge_direction(Vector2(1, 0)) == Vector2(1, 0), "steering right dodged %s" % Combat.dodge_direction(Vector2(1, 0)))
	check(Combat.dodge_direction(Vector2.ZERO) == Vector2(0, 1), "standing still dodged %s, not back" % Combat.dodge_direction(Vector2.ZERO))


func test_a_dodge_guards_only_at_its_start() -> void:
	check(Combat.dodge_guards(0.1), "not guarded early in the dodge")
	check(not Combat.dodge_guards(Combat.DODGE_GUARD + 0.01), "still guarded after the window")
	check(Combat.incoming(40.0, {"dodging": true}).outcome == Combat.Outcome.DODGED, "a blow during a dodge landed")


func test_small_things_fly_and_bosses_barely_budge() -> void:
	var crawler := Combat.knockback(20.0, float(Creatures.DEFS.crawler.size))
	var queen := Combat.knockback(20.0, float(Creatures.DEFS.queen.size))
	check(crawler > 3.0 and queen < 1.0, "20 damage shoves a crawler %.1f m/s, the queen %.1f" % [crawler, queen])
	check(Combat.knockback(1000.0, 0.5) <= 8.0, "a huge blow shoves without limit")


## Player's jump speed and gravity: the pure suite can't load Player, which needs the Gamepad autoload.
const JUMP_VELOCITY := 6.5
const GRAVITY := 18.0


func test_falls_hurt_past_a_safe_speed() -> void:
	check(Combat.fall_damage(JUMP_VELOCITY) == 0.0, "a jump's landing hurts")
	var ten := Combat.fall_damage(sqrt(2.0 * GRAVITY * 10.0))
	var twenty := Combat.fall_damage(sqrt(2.0 * GRAVITY * 20.0))
	check(ten > 40.0 and ten < 100.0, "a 10 m drop costs %.0f" % ten)
	check(twenty >= 100.0, "a 20 m drop costs only %.0f" % twenty)


func test_heavy_blows_get_through_plates_and_stagger() -> void:
	var plates := float(Creatures.DEFS.stalker.armor)
	var blade := float(Gear.DEFS.iron_blade.damage)
	var light := Combat.blow(blade, 1.0, plates)
	var heavy := Combat.blow(blade * Combat.HEAVY_DAMAGE, Combat.HEAVY_STAGGER, plates)
	check(float(heavy.damage) > float(light.damage) * Combat.HEAVY_DAMAGE, "plates blunt a heavy blow as much as a light one: %s vs %s" % [heavy, light])
	check(float(heavy.stagger) >= float(Creatures.DEFS.stalker.stagger), "a heavy blade blow doesn't stagger a stalker: %s" % [heavy])
	check(float(light.stagger) * 3.0 < float(Creatures.DEFS.stalker.stagger), "three light blows stagger a stalker: %s" % [light])
	var bare := Combat.blow(blade, 1.0, 0.0)
	check(float(bare.damage) == blade and float(bare.stagger) == blade, "an unplated crawler took %s" % [bare])
	check(Combat.HEAVY_STAMINA * 0.5 > SWING_STAMINA, "a heavy blow costs barely more than a light one")


## Player.SWING_STAMINA (see JUMP_VELOCITY above for why it is copied).
const SWING_STAMINA := 6.0


func test_lock_picks_what_you_look_at() -> void:
	var me := Vector3.ZERO
	var ahead := Vector3(0, 0, -1)
	var targets := [Vector3(0, 0, 8), Vector3(6, 0, -6), Vector3(0.5, 0, -10), Vector3(0, 0, -30)]
	check(Combat.lock_pick(me, ahead, targets) == 2, "picked %d, not the one straight ahead" % Combat.lock_pick(me, ahead, targets))
	check(Combat.lock_pick(me, ahead, [Vector3(0, 0, 8), Vector3(0, 0, -30)]) == -1, "locked onto something behind or too far")
	check(Combat.lock_pick(me, ahead, []) == -1, "locked onto nothing")
	var yaw := Combat.yaw_toward(me, Vector3(5, 0, -5))
	var forward := Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
	check(forward.distance_to(Vector3(1, 0, -1).normalized()) < 0.001, "yaw %.2f looks along %s" % [yaw, forward])
