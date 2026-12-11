## Damage maths, ported from v7's combat.ts: Valheim's armour curve, blocking, parrying and guard breaks.
## One damage number per blow for now; damage types come with the gear that needs them. Pure.
class_name VoidCombat
extends RefCounted

const BLOCK_STAMINA_BASE := 10.0
const BLOCK_STAMINA_PER_DAMAGE := 0.5
## Raise the guard this long before a blow lands to parry it (seconds).
const PARRY_WINDOW := 0.25
## A parried attacker is stunned this long (seconds).
const PARRY_STUN := 2.0

## The suit's boost dodge: costs stamina and a breath of air (the thrusters vent it), skids you this far
## over this long, and blows can't touch you for the first part of it.
const DODGE_STAMINA := 15.0
const DODGE_AIR := 2.0
const DODGE_DISTANCE := 4.5
const DODGE_SECONDS := 0.4
const DODGE_GUARD := 0.3

## Hit-stop: the world freezes this long when a blow lands, longer on a parry (seconds), so a hit feels
## like it connected.
const HIT_STOP := 0.06
## A heavy blow freezes the frame a little longer, so its weight lands.
const HEAVY_HIT_STOP := 0.1
## A kill slows the world to this for KILL_SLOW_S (real seconds): a beat to see it fall.
const KILL_SLOW := 0.35
const KILL_SLOW_S := 0.12
const PARRY_STOP := 0.12

## Heavy swing: hold the strike this long to wind it up. It costs more stamina, lands later and recovers
## slower, but hits harder and staggers far more. Armour takes the same flat bite out of every blow, so
## one heavy blow gets through plates that shrug off light ones.
const HEAVY_HOLD := 0.35
const HEAVY_STAMINA := 18.0
const HEAVY_DAMAGE := 1.8
const HEAVY_STAGGER := 2.5
## Until the next swing after a heavy one (seconds); it lands when the chop's clip says.
const HEAVY_COOLDOWN := 1.3

## The light combo: a swing, a back-swing across the body, an overhead chop. A press within COMBO_GAP of
## the last swing's start chains to the next step; the third ends the chain. Each step hits for its share
## of a light blow and holds off the next press for its cooldown, the chop longest.
const COMBO_GAP := 1.2
const COMBO_DAMAGE: Array[float] = [1.0, 1.0, 1.4]
const COMBO_COOLDOWN: Array[float] = [0.55, 0.5, 0.9]


## The combo step a light swing plays, after `last_step` (-1 for none) `since_last` seconds ago.
static func combo_next(last_step: int, since_last: float) -> int:
	if last_step < 0 or since_last > COMBO_GAP:
		return 0
	return (last_step + 1) % COMBO_DAMAGE.size()

## Lock-on: picks a creature within this range in front of where you look, and lets go past LOCK_BREAK.
const LOCK_RANGE := 18.0
const LOCK_BREAK := 26.0
## The least dot of the aim with the way to a creature for it to be picked (about 78° either side).
const LOCK_CONE := 0.2

enum Outcome { HIT, BLOCKED, PARRIED, GUARD_BREAK, DODGED }


## Armour: flat reduction against big hits, quadratic falloff against small ones.
static func apply_armor(damage: float, armor: float) -> float:
	if damage <= 0.0:
		return 0.0
	if armor <= 0.0:
		return damage
	return damage - armor if armor < damage / 2.0 else damage * damage / (armor * 4.0)


## A shield takes this share of a bare guard's stamina to block.
const SHIELD_STAMINA := 0.6


## What a blow does to a defender. `d` keys: blocking, parrying, dodging, stamina, block_power, armor,
## stamina_scale (a shield's SHIELD_STAMINA).
## Returns {damage, stamina_cost, outcome}.
static func incoming(raw: float, d: Dictionary) -> Dictionary:
	if d.get("dodging", false):
		return {"damage": 0.0, "stamina_cost": 0.0, "outcome": Outcome.DODGED}
	var armor: float = d.get("armor", 0.0)
	if not d.get("blocking", false):
		return {"damage": apply_armor(raw, armor), "stamina_cost": 0.0, "outcome": Outcome.HIT}
	var cost := (BLOCK_STAMINA_BASE + raw * BLOCK_STAMINA_PER_DAMAGE) * float(d.get("stamina_scale", 1.0))
	var stamina: float = d.stamina
	if stamina < cost:
		return {"damage": apply_armor(raw, armor), "stamina_cost": stamina, "outcome": Outcome.GUARD_BREAK}
	var power: float = d.block_power
	if d.get("parrying", false) and power * 2.0 >= raw:
		return {"damage": 0.0, "stamina_cost": cost * 0.5, "outcome": Outcome.PARRIED}
	return {"damage": apply_armor(apply_armor(raw, power), armor), "stamina_cost": cost, "outcome": Outcome.BLOCKED}


## What a blow of `damage` does to a creature with `armor`: {damage it takes, stagger it builds}. Heavy
## blows build `stagger_scale` times their damage in stagger (1 for light ones).
static func blow(damage: float, stagger_scale: float, armor: float) -> Dictionary:
	var dealt := apply_armor(damage, armor)
	return {"damage": dealt, "stagger": dealt * stagger_scale}


## Which of `targets` (positions) a lock from `me` looking along `aim` picks: the one nearest the aim,
## distance breaking near ties; -1 when none is in range and in front.
static func lock_pick(me: Vector3, aim: Vector3, targets: Array) -> int:
	var flat_aim := Vector3(aim.x, 0, aim.z).normalized()
	var best := -1
	var best_score := INF
	for i in targets.size():
		var to: Vector3 = targets[i] - me
		to.y = 0.0
		var d := to.length()
		if d > LOCK_RANGE or d < 0.01:
			continue
		var along := flat_aim.dot(to / d)
		if along < LOCK_CONE:
			continue
		var score := (1.0 - along) * LOCK_RANGE + d
		if score < best_score:
			best_score = score
			best = i
	return best


## The camera yaw (Player.view_yaw) that looks from `from` toward `to`.
static func yaw_toward(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


## Which way a dodge goes, in the camera's frame (x right, y back): where you steer, or straight back
## when you aren't steering.
static func dodge_direction(input: Vector2) -> Vector2:
	return input.normalized() if input.length() > 0.2 else Vector2(0, 1)


## Whether a dodge `elapsed` seconds old still dodges blows.
static func dodge_guards(elapsed: float) -> bool:
	return elapsed >= 0.0 and elapsed < DODGE_GUARD


## How fast a blow of `damage` shoves a creature of `size` back (m/s): small things fly, bosses barely
## budge.
static func knockback(damage: float, size: float) -> float:
	return clampf(damage / (4.0 * size * size), 0.0, 8.0)


## Landing faster than this hurts (m/s): about a 3.4 m drop at home gravity; a jump lands well under it.
const FALL_SAFE := 11.0
## Damage per m/s over the safe speed: a 10 m drop costs about two thirds of a fresh pilot's health,
## 20 m kills.
const FALL_DAMAGE_PER := 8.0


static func fall_damage(landing_speed: float) -> float:
	return maxf(0.0, landing_speed - FALL_SAFE) * FALL_DAMAGE_PER


## v14 PT9: what a pilot stepping out of a ship over a drop of `drop` metres (in `gravity` m/s², with
## `health` left and blows scaled by `scale`) is told first, "" when the landing is safe. The game holds the
## first E back with this; a second E jumps anyway.
static func drop_warning(drop: float, gravity: float, health: float, scale: float = 1.0) -> String:
	var hurt := fall_damage(sqrt(2.0 * gravity * maxf(0.0, drop))) * scale
	if hurt <= 0.0:
		return ""
	return "A %d m drop below: the fall would %s. Land first, or E again to jump." % [roundi(drop), "kill you" if hurt >= health else "hurt"]


## A blow that gets this much through the armour may crack the suit, likelier the harder it lands, up to
## BREACH_CHANCE_MAX; a landing this fast (m/s) always does.
const BREACH_FROM := 25.0
const BREACH_CHANCE_MAX := 0.8
const FALL_BREACH := 18.0


static func breach_chance(damage_taken: float) -> float:
	return clampf((damage_taken - BREACH_FROM) / 50.0, 0.0, BREACH_CHANCE_MAX)
