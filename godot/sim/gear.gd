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
	# Suits: armour against blows (see Combat.apply_armor), worn just by carrying them.
	# Insulation: the share of the cold or the heat outside a suit keeps out (see Cold.chill).
	"hide_suit": {"slot": "suit", "tier": 1, "armor": 4.0, "insulation": 0.15},
	"plated_suit": {"slot": "suit", "tier": 2, "armor": 10.0, "insulation": 0.3},
	"cobalt_suit": {"slot": "suit", "tier": 3, "armor": 20.0, "insulation": 0.5},
}


## The armour of the best suit carried; 0 with none.
static func armor(inv: Dictionary) -> float:
	var suit := best(inv, "suit")
	return 0.0 if suit == "" else float(DEFS[suit].armor)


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


## `cond` after one landed blow with `id`.
static func worn(cond: Dictionary, id: String) -> Dictionary:
	var out := cond.duplicate()
	out[id] = maxf(0.0, condition(cond, id) - float(WEAR[DEFS[id].slot]))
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
