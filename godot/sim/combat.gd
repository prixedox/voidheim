## Damage maths, ported from v7's combat.ts: Valheim's armour curve, blocking, parrying and guard breaks.
## One damage number per blow for now; damage types come with the gear that needs them. Pure.
class_name Combat
extends RefCounted

const BLOCK_STAMINA_BASE := 10.0
const BLOCK_STAMINA_PER_DAMAGE := 0.5
## Raise the guard this long before a blow lands to parry it (seconds).
const PARRY_WINDOW := 0.25
## A parried attacker is stunned this long (seconds).
const PARRY_STUN := 2.0

enum Outcome { HIT, BLOCKED, PARRIED, GUARD_BREAK, DODGED }


## Armour: flat reduction against big hits, quadratic falloff against small ones.
static func apply_armor(damage: float, armor: float) -> float:
	if damage <= 0.0:
		return 0.0
	if armor <= 0.0:
		return damage
	return damage - armor if armor < damage / 2.0 else damage * damage / (armor * 4.0)


## What a blow does to a defender. `d` keys: blocking, parrying, dodging, stamina, block_power, armor.
## Returns {damage, stamina_cost, outcome}.
static func incoming(raw: float, d: Dictionary) -> Dictionary:
	if d.get("dodging", false):
		return {"damage": 0.0, "stamina_cost": 0.0, "outcome": Outcome.DODGED}
	var armor: float = d.get("armor", 0.0)
	if not d.get("blocking", false):
		return {"damage": apply_armor(raw, armor), "stamina_cost": 0.0, "outcome": Outcome.HIT}
	var cost := BLOCK_STAMINA_BASE + raw * BLOCK_STAMINA_PER_DAMAGE
	var stamina: float = d.stamina
	if stamina < cost:
		return {"damage": apply_armor(raw, armor), "stamina_cost": stamina, "outcome": Outcome.GUARD_BREAK}
	var power: float = d.block_power
	if d.get("parrying", false) and power * 2.0 >= raw:
		return {"damage": 0.0, "stamina_cost": cost * 0.5, "outcome": Outcome.PARRIED}
	return {"damage": apply_armor(apply_armor(raw, power), armor), "stamina_cost": cost, "outcome": Outcome.BLOCKED}
