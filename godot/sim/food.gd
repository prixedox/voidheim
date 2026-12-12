## Food, Valheim-style: up to three different meals at once, each raising max health and stamina and
## healing over time until it wears off. A meal can't be eaten again while it lasts, so mixing foods is
## what makes you strong. Pure.
class_name Food
extends RefCounted

const MAX_MEALS := 3
## id -> {health and stamina added to the max, regen (health per second), seconds it lasts}
const DEFS := {
	"ration": {"health": 40.0, "stamina": 20.0, "regen": 1.0, "seconds": 600.0},
	"fish_fillet": {"health": 20.0, "stamina": 45.0, "regen": 0.5, "seconds": 600.0},
	"ember_skewer": {"health": 60.0, "stamina": 15.0, "regen": 1.5, "seconds": 900.0},
	"frost_broth": {"health": 35.0, "stamina": 35.0, "regen": 2.5, "seconds": 900.0},
	# Galley meals from crops (see Farm): stronger and longer than field food.
	"lichen_bread": {"health": 30.0, "stamina": 30.0, "regen": 1.0, "seconds": 900.0},
	"tuber_mash": {"health": 50.0, "stamina": 20.0, "regen": 1.5, "seconds": 1200.0},
	"bean_stew": {"health": 55.0, "stamina": 45.0, "regen": 2.0, "seconds": 1200.0},
	"melon_slices": {"health": 15.0, "stamina": 60.0, "regen": 1.0, "seconds": 900.0},
	"lichen_roast": {"health": 70.0, "stamina": 25.0, "regen": 2.0, "seconds": 1500.0},
	"fish_pie": {"health": 45.0, "stamina": 55.0, "regen": 2.0, "seconds": 1500.0},
	"spiced_skewer": {"health": 80.0, "stamina": 20.0, "regen": 2.5, "seconds": 1500.0},
	"frost_salad": {"health": 30.0, "stamina": 70.0, "regen": 2.0, "seconds": 1500.0},
	"hearty_broth": {"health": 70.0, "stamina": 60.0, "regen": 3.0, "seconds": 1800.0},
	"melon_tart": {"health": 40.0, "stamina": 85.0, "regen": 2.0, "seconds": 1800.0},
	"chitin_crisps": {"health": 35.0, "stamina": 40.0, "regen": 1.5, "seconds": 1200.0},
	"trail_mix": {"health": 40.0, "stamina": 40.0, "regen": 1.0, "seconds": 2400.0},
	# v11 foods from every world, each best at one thing: Cinder's chili the most health, Verdance's wrap the
	# fastest healing, Rime's jerky the longest, the Belt's porridge the most stamina, and the feast (three
	# galley meals in one) the most of everything for a single slot.
	"ember_chili": {"health": 100.0, "stamina": 10.0, "regen": 1.5, "seconds": 1800.0},
	"verdant_wrap": {"health": 50.0, "stamina": 50.0, "regen": 4.0, "seconds": 1200.0},
	"frost_jerky": {"health": 45.0, "stamina": 30.0, "regen": 1.0, "seconds": 3600.0},
	"drift_porridge": {"health": 20.0, "stamina": 100.0, "regen": 1.5, "seconds": 1800.0},
	"outhold_feast": {"health": 90.0, "stamina": 80.0, "regen": 3.5, "seconds": 2400.0},
}


## The food worth eating next from `inv` given what's in `meals` ({id: seconds left}): the one carried,
## not being eaten, adding the most health and stamina; "" if none, or no room for another meal.
static func pick(inv: Dictionary, meals: Dictionary) -> String:
	if meals.size() >= MAX_MEALS:
		return ""
	var best := ""
	for id: String in DEFS:
		if Inventory.count(inv, id) <= 0 or meals.has(id):
			continue
		if best == "" or _worth(id) > _worth(best):
			best = id
	return best


## Why F ate nothing (`pick` gave ""): full, or every food carried is a meal already on (v14 PT18: with more
## rations in the pack it said there was nothing new to eat and to cook meat, as if the pack were empty).
static func refusal(inv: Dictionary, meals: Dictionary) -> String:
	if meals.size() >= MAX_MEALS:
		return "You're full."
	for id: String in meals:
		if Inventory.count(inv, id) > 0:
			return "You're still eating a %s (%d min left): only a different food adds to it." % [Items.display_name(id), ceili(float(meals[id]) / 60.0)]
	return "Nothing new to eat. Cook meat or fish at a fabricator."


static func _worth(id: String) -> float:
	return float(DEFS[id].health) + float(DEFS[id].stamina)


## `meals` after eating `id`: a fresh meal added.
static func eat(meals: Dictionary, id: String) -> Dictionary:
	assert(DEFS.has(id) and not meals.has(id) and meals.size() < MAX_MEALS, "can't eat %s with %s" % [id, meals])
	var out := meals.duplicate()
	out[id] = float(DEFS[id].seconds)
	return out


## `meals` after `dt` seconds: each wears down, and the finished ones are gone.
static func step(meals: Dictionary, dt: float) -> Dictionary:
	var out := {}
	for id: String in meals:
		var left := float(meals[id]) - dt
		if left > 0.0:
			out[id] = left
	return out


## What the meals add together: {health, stamina, regen}.
static func bonus(meals: Dictionary) -> Dictionary:
	var b := {"health": 0.0, "stamina": 0.0, "regen": 0.0}
	for id: String in meals:
		for k: String in b:
			b[k] += float(DEFS[id][k])
	return b
