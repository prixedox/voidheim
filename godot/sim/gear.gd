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
	"hide_suit": {"slot": "suit", "tier": 1, "armor": 4.0},
	"plated_suit": {"slot": "suit", "tier": 2, "armor": 10.0},
	"cobalt_suit": {"slot": "suit", "tier": 3, "armor": 20.0},
}


## The armour of the best suit carried; 0 with none.
static func armor(inv: Dictionary) -> float:
	var suit := best(inv, "suit")
	return 0.0 if suit == "" else float(DEFS[suit].armor)


static func is_gear(id: String) -> bool:
	return DEFS.has(id)


## The best item for a slot among those held, or "" if none.
static func best(inv: Dictionary, slot: String) -> String:
	var pick := ""
	for id: String in inv:
		if DEFS.has(id) and DEFS[id].slot == slot and (pick == "" or int(DEFS[id].tier) > int(DEFS[pick].tier)):
			pick = id
	return pick
