## Tools and weapons: what slot each fills, its tier and how hard it hits. The grid of tiers is the grind:
## each new drill opens harder nodes, each new weapon harder creatures. Pure.
class_name Gear
extends RefCounted

## item id -> {slot: "drill" | "weapon", tier, damage}
const DEFS := {
	"hand_drill": {"slot": "drill", "tier": 1, "damage": 20.0},
	"plasma_drill": {"slot": "drill", "tier": 2, "damage": 35.0},
	"cobalt_drill": {"slot": "drill", "tier": 3, "damage": 55.0},
	"iron_blade": {"slot": "weapon", "tier": 1, "damage": 18.0},
	"copper_mace": {"slot": "weapon", "tier": 2, "damage": 30.0},
	"cobalt_blade": {"slot": "weapon", "tier": 3, "damage": 48.0},
}


static func is_gear(id: String) -> bool:
	return DEFS.has(id)


## The best item for a slot among those held, or "" if none.
static func best(inv: Dictionary, slot: String) -> String:
	var pick := ""
	for id: String in inv:
		if DEFS.has(id) and DEFS[id].slot == slot and (pick == "" or int(DEFS[id].tier) > int(DEFS[pick].tier)):
			pick = id
	return pick
