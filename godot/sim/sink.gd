## The sink (Satisfactory's AWESOME Sink): a machine that takes any surplus off the belts and pays
## credits for it, more for items that took more making; credits buy supplies at the milestone terminal.
## Credits are the game's, like milestones. Pure.
class_name Sink
extends RefCounted

## What credits buy at the terminal: item -> price.
const SHOP := {"hydrogen_cell": 30, "oxygen_canister": 20, "suit_patch": 15, "iron_bolt": 4, "fuel_rod": 120, "frost_bean_seed": 25, "melon_seed": 25}

static var _values := {}
static var _made_by := {}


## Credits one `id` is worth: 1 for what is dug or found, else what its recipe's inputs are worth, plus a
## fifth for the work, shared over how many the recipe makes.
static func value(id: String) -> int:
	if _made_by.is_empty():
		for r: String in Recipes.DEFS:
			for out: String in Recipes.DEFS[r].out:
				# What is dug stays worth 1, though a converter can make it too.
				if not Factory.ORE_OF.values().has(out):
					_made_by[out] = r
	return int(_value_of(id, []))


static func _value_of(id: String, seen: Array) -> float:
	if _values.has(id):
		return float(_values[id])
	if not _made_by.has(id) or seen.has(id):
		return 1.0
	var r: Dictionary = Recipes.DEFS[_made_by[id]]
	var inputs := 0.0
	for item: String in r.in:
		inputs += _value_of(item, seen + [id]) * int(r.in[item])
	var v := maxf(1.0, ceilf(inputs * 1.2 / float(r.out[id])))
	_values[id] = v
	return v


static func valid_credits(v: Variant) -> bool:
	return typeof(v) in [TYPE_INT, TYPE_FLOAT] and float(v) >= 0.0 and float(v) == floorf(float(v))
