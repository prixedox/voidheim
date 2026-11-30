## Tools and weapons: what slot each fills, its tier and how hard it hits. The grid of tiers is the grind:
## each new drill opens harder nodes, each new weapon harder creatures. Pure.
class_name Gear
extends RefCounted

## item id -> {slot: "drill" | "weapon" | "suit", tier, damage (drills and weapons) or armor (suits)}
const DEFS := {
	"hand_drill": {"slot": "drill", "tier": 1, "damage": 20.0},
	"plasma_drill": {"slot": "drill", "tier": 2, "damage": 35.0},
	"cobalt_drill": {"slot": "drill", "tier": 3, "damage": 55.0},
	"iron_blade": {"slot": "weapon", "tier": 1, "damage": 18.0},
	"copper_mace": {"slot": "weapon", "tier": 2, "damage": 30.0},
	"cobalt_blade": {"slot": "weapon", "tier": 3, "damage": 48.0},
	"titanium_drill": {"slot": "drill", "tier": 4, "damage": 80.0},
	"iridium_drill": {"slot": "drill", "tier": 5, "damage": 115.0},
	"iridium_blade": {"slot": "weapon", "tier": 5, "damage": 96.0},
	"titanium_blade": {"slot": "weapon", "tier": 4, "damage": 68.0},
	# Casters fire bolts (see Ranged): a slot of their own, beside the blade.
	"bolt_caster": {"slot": "ranged", "tier": 2, "damage": 26.0},
	"rail_caster": {"slot": "ranged", "tier": 4, "damage": 55.0},
	# Shields, strapped to the left forearm: how much a raised guard soaks per blow (see Combat.incoming).
	"iron_shield": {"slot": "shield", "tier": 2, "block": 24.0},
	"cobalt_shield": {"slot": "shield", "tier": 3, "block": 40.0},
	"titanium_shield": {"slot": "shield", "tier": 4, "block": 60.0},
	"iridium_shield": {"slot": "shield", "tier": 5, "block": 85.0},
	# Suits: armour against blows (see Combat.apply_armor), worn just by carrying them.
	# Insulation: the share of the cold or the heat outside a suit keeps out (see Cold.chill).
	"hide_suit": {"slot": "suit", "tier": 1, "armor": 4.0, "insulation": 0.15},
	"plated_suit": {"slot": "suit", "tier": 2, "armor": 10.0, "insulation": 0.3},
	"cobalt_suit": {"slot": "suit", "tier": 3, "armor": 20.0, "insulation": 0.5},
	"titanium_suit": {"slot": "suit", "tier": 4, "armor": 32.0, "insulation": 0.6},
	"iridium_suit": {"slot": "suit", "tier": 5, "armor": 46.0, "insulation": 0.7},
	# Tier 6 (v11 J10): made from the late chain's parts, not a world's ore, so no deposit waits on them.
	"composite_drill": {"slot": "drill", "tier": 6, "damage": 150.0},
	"composite_blade": {"slot": "weapon", "tier": 6, "damage": 125.0},
	"plasma_caster": {"slot": "ranged", "tier": 6, "damage": 80.0},
	"composite_shield": {"slot": "shield", "tier": 6, "block": 110.0},
	"composite_suit": {"slot": "suit", "tier": 6, "armor": 60.0, "insulation": 0.8},
}


## Upgrades, Valheim's quality levels: each piece of gear goes from level 1 to MAX_LEVEL at an
## UPGRADE_STATION, each level adding LEVEL_GAIN of its damage or armour and making it wear slower.
## `levels` holds only upgraded gear ({id: 2 … MAX_LEVEL}).
const MAX_LEVEL := 3
const LEVEL_GAIN := 0.2
const LEVEL_WEAR := 0.25
const UPGRADE_STATION := "fabricator"
## An upgrade costs this share of the recipe's inputs per level gained over 1, rounded up.
const UPGRADE_SHARE := 0.5
## The drill you start with has no recipe.
const STARTER_UPGRADE := {"hand_drill": {"iron_ingot": 4, "circuit": 1}}


static func level(levels: Dictionary, id: String) -> int:
	return int(levels.get(id, 1))


## How much stronger `id` is for its level: 1 at level 1.
static func level_scale(levels: Dictionary, id: String) -> float:
	return 1.0 + LEVEL_GAIN * (level(levels, id) - 1)


## The damage `id` deals at its level.
static func damage(levels: Dictionary, id: String) -> float:
	return float(DEFS[id].damage) * level_scale(levels, id)


## What raising `id` to level `to` costs.
static func upgrade_cost(id: String, to: int) -> Dictionary:
	assert(to >= 2 and to <= MAX_LEVEL, "no level %d" % to)
	var made: Dictionary = STARTER_UPGRADE[id] if STARTER_UPGRADE.has(id) else Recipes.DEFS[id].in
	var cost := {}
	for item: String in made:
		cost[item] = ceili(int(made[item]) * UPGRADE_SHARE * (to - 1))
	return cost


static func upgraded(levels: Dictionary, id: String) -> Dictionary:
	var out := levels.duplicate()
	out[id] = mini(level(levels, id) + 1, MAX_LEVEL)
	return out


## Whether `v` is well-formed levels from a save.
static func valid_levels(v: Variant) -> bool:
	if typeof(v) != TYPE_DICTIONARY:
		return false
	for id: Variant in v:
		var l: Variant = v[id]
		if typeof(id) != TYPE_STRING or not DEFS.has(str(id)) or typeof(l) not in [TYPE_INT, TYPE_FLOAT] or float(l) != floorf(float(l)) or float(l) < 2.0 or float(l) > MAX_LEVEL:
			return false
	return true


## The armour of the best suit carried, at its level; 0 with none.
static func armor(inv: Dictionary, levels: Dictionary = {}) -> float:
	var suit := best(inv, "suit")
	return 0.0 if suit == "" else float(DEFS[suit].armor) * level_scale(levels, suit)


## What the best shield carried soaks per blow, at its level; 0 with none.
static func block_power(inv: Dictionary, levels: Dictionary) -> float:
	var shield := best(inv, "shield")
	return 0.0 if shield == "" else float(DEFS[shield].block) * level_scale(levels, shield)


## The insulation of the best suit carried; 0 with none.
static func insulation(inv: Dictionary) -> float:
	var suit := best(inv, "suit")
	return 0.0 if suit == "" else float(DEFS[suit].insulation)


static func is_gear(id: String) -> bool:
	return DEFS.has(id)


## The best item for a slot among those held, or "" if none.
static func best(inv: Dictionary, slot: String) -> String:
	var pick := ""
	for id: String in inv:
		if DEFS.has(id) and DEFS[id].slot == slot and (pick == "" or int(DEFS[id].tier) > int(DEFS[pick].tier)):
			pick = id
	return pick


## Wear: each landed blow takes this share of a drill's or weapon's condition, so a tool lasts a few
## hundred blows, about an evening's work, before it needs a fabricator.
const WEAR := {"drill": 0.0025, "weapon": 0.005}
## Below this condition a tool is worn and hits with WORN_HIT of its strength. It never breaks outright:
## losing a tool mid-cave would cost hours, a worn one only costs time.
const WORN := 0.25
const WORN_HIT := 0.6
## Repair takes this share of the recipe's inputs (rounded up) at this station.
const REPAIR_SHARE := 0.3
const REPAIR_STATION := "fabricator"
## Gear you start with has no recipe to take a share of.
const STARTER_REPAIR := {"hand_drill": {"stone": 4, "iron_ore": 1}}


## How sound a tool is, 0..1. `condition` holds only tools that have worn ({id: 0..1}); the rest are whole.
## shortcut: one condition per item id, so a spare of the same tool shares it; track per copy if spares matter.
static func condition(cond: Dictionary, id: String) -> float:
	return float(cond.get(id, 1.0))


## `cond` after one landed blow with `id` at its level.
static func worn(cond: Dictionary, id: String, levels: Dictionary = {}) -> Dictionary:
	var out := cond.duplicate()
	out[id] = maxf(0.0, condition(cond, id) - float(WEAR[DEFS[id].slot]) / (1.0 + LEVEL_WEAR * (level(levels, id) - 1)))
	return out


static func is_worn(cond: Dictionary, id: String) -> bool:
	return condition(cond, id) < WORN


## What share of its strength `id` hits with.
static func hit_scale(cond: Dictionary, id: String) -> float:
	return WORN_HIT if is_worn(cond, id) else 1.0


static func wears(id: String) -> bool:
	return DEFS.has(id) and WEAR.has(DEFS[id].slot)


## What repairing `id` costs: a share of what it took to make.
static func repair_cost(id: String) -> Dictionary:
	if STARTER_REPAIR.has(id):
		return STARTER_REPAIR[id]
	var made: Dictionary = Recipes.DEFS[id].in
	var cost := {}
	for item: String in made:
		cost[item] = ceili(int(made[item]) * REPAIR_SHARE)
	return cost


static func repaired(cond: Dictionary, id: String) -> Dictionary:
	var out := cond.duplicate()
	out.erase(id)
	return out


## Whether `v` is a well-formed condition from a save.
static func valid_condition(v: Variant) -> bool:
	if typeof(v) != TYPE_DICTIONARY:
		return false
	for id: Variant in v:
		var c: Variant = v[id]
		if typeof(id) != TYPE_STRING or not wears(str(id)) or typeof(c) not in [TYPE_INT, TYPE_FLOAT] or float(c) < 0.0 or float(c) > 1.0:
			return false
	return true
