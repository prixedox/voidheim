## Milestones, Satisfactory's HUB: a terminal you build takes deliveries of parts, tier by tier, and each
## tier done opens more machines and pieces to build. Terraforming machines stay gated by the planet's
## stage instead (Build.PIECES "stage"). Progress is the game's, not a world's: tiers done and what has
## been handed in towards the next. Pure.
class_name Milestones
extends RefCounted

## In order: {name, cost {item: n}, unlocks [Build piece kinds], ships [Ship.BLOCKS kinds] (optional),
## recipes [Recipes.DEFS ids] (optional)}. Pieces, blocks and recipes not listed are open from the start.
const TIERS := [
	{"name": "Logistics", "cost": {"plate": 20, "wire": 20}, "unlocks": ["splitter", "merger", "battery", "lift"]},
	{"name": "Assembly", "cost": {"plate": 40, "wire": 40, "iron_ingot": 30, "copper_ingot": 20}, "unlocks": ["assembler", "wind_turbine"]},
	{"name": "Throughput", "cost": {"circuit": 20, "steel": 10, "rotor": 10, "frame": 5}, "unlocks": ["fast_belt", "fuel_generator"]},
	{"name": "Shipping", "cost": {"computer": 5, "motor": 10, "aluminium_ingot": 20}, "unlocks": ["landing_pad", "geothermal"]},
	{"name": "Heavy Industry", "cost": {"frame": 20, "motor": 10, "steel": 50}, "unlocks": ["foundry", "manufacturer", "miner_2", "big_chest", "sink"]},
	{"name": "Deep Mining", "cost": {"computer": 20, "heat_sink": 20, "frame": 40}, "unlocks": ["miner_3", "fission_plant", "rapid_belt"]},
	# v11 J7: plastic is melted by hand at a smelter before the refinery; boards printed by hand before the packager.
	{"name": "Refining", "cost": {"titanium_alloy": 40, "motor": 40, "computer": 18, "plastic": 50}, "unlocks": ["refinery"]},
	{"name": "Packaging", "cost": {"board": 70, "plastic": 140, "supercomputer": 7, "heat_sink": 50}, "unlocks": ["packager"]},
	# v11 J8: the late-game chain's parts are made by hand at a level-3 fabricator before their machines.
	{"name": "Advanced Materials", "cost": {"cobalt_steel": 70, "alclad": 110, "carbon_fibre": 50, "coolant": 50, "insulated_cable": 110}, "unlocks": ["blender", "converter"]},
	{"name": "Holder Tech", "cost": {"heavy_frame": 18, "superconductor": 40, "cooling_system": 18, "holder_cipher": 8, "servo": 18, "sensor": 18}, "unlocks": ["accelerator", "encoder"]},
	# v11, J10's leftovers: the late parts open the late drive: the plasma thruster and the fusion reactor.
	{"name": "Fusion Drive", "cost": {"capacitor": 40, "ai_core": 7, "plasma_nozzle": 14, "ballistic_plate": 40}, "unlocks": [], "ships": ["plasma_thruster", "fusion_reactor"]},
	# v11 Length: the last two tiers put tier-6 gear and the other late blocks on the ladder, and ask for
	# the packager's boards, plastic and supercomputers in bulk (also through control units and hull casings).
	{"name": "Composite Arms", "cost": {"control_unit": 50, "board": 290, "plastic": 470, "composite_plate": 90, "carbon_fibre": 290, "servo": 50},
		"unlocks": [], "recipes": ["composite_drill", "composite_blade", "composite_shield", "composite_suit", "plasma_caster"]},
	{"name": "Late Hulls", "cost": {"control_unit": 90, "hull_casing": 140, "supercomputer": 60, "capacitor": 60, "heavy_frame": 50, "sensor": 60},
		"unlocks": [], "ships": ["composite_armor", "servo_gyro", "supercapacitor", "reinforced_cargo"]},
]


## The tier (1-based) that opens piece `kind`; 0 when it is open from the start.
static func tier_of(kind: String) -> int:
	for i in TIERS.size():
		if (TIERS[i].unlocks as Array).has(kind):
			return i + 1
	return 0


## The tier (1-based) that opens ship block `kind` (Ship.BLOCKS); 0 when it is open from the start.
static func ship_tier_of(kind: String) -> int:
	for i in TIERS.size():
		if (TIERS[i].get("ships", []) as Array).has(kind):
			return i + 1
	return 0


## The tier (1-based) that opens recipe `id` (Recipes.DEFS); 0 when it is open from the start.
static func recipe_tier_of(id: String) -> int:
	for i in TIERS.size():
		if (TIERS[i].get("recipes", []) as Array).has(id):
			return i + 1
	return 0


## The names of what tier `t` ({unlocks, ships, recipes}) opens, ship blocks marked as such.
static func opens(t: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for kind: String in t.unlocks:
		out.append(VoidBuild.PIECES[kind].name)
	for kind: String in t.get("ships", []):
		out.append("ship %s" % Ship.BLOCKS[kind].name)
	for id: String in t.get("recipes", []):
		out.append(Items.display_name((Recipes.DEFS[id].out as Dictionary).keys()[0]))
	return out


## Whether `kind` can be built with `done` tiers finished.
static func open(kind: String, done: int) -> bool:
	return tier_of(kind) <= done


## What tier `done` + 1 still needs after `paid`: {item: n}, empty when every tier is done. `tiers` is
## any ladder of {cost} paid in turn the same way: TIERS, or the Beacon's phases.
static func remaining(done: int, paid: Dictionary, tiers: Array = TIERS) -> Dictionary:
	if done >= tiers.size():
		return {}
	var out := {}
	var cost: Dictionary = tiers[done].cost
	for id: String in cost:
		var left := int(cost[id]) - int(paid.get(id, 0))
		if left > 0:
			out[id] = left
	return out


## The part of `offer` ({item: n}) that the next tier still takes.
static func takes(done: int, paid: Dictionary, offer: Dictionary, tiers: Array = TIERS) -> Dictionary:
	var need := remaining(done, paid, tiers)
	var out := {}
	for id: String in offer:
		var n := mini(int(offer[id]), int(need.get(id, 0)))
		if n > 0:
			out[id] = n
	return out


## Hand `items` in: {done, paid} after, the tier finished (and paid emptied) once nothing remains.
static func deliver(done: int, paid: Dictionary, items: Dictionary, tiers: Array = TIERS) -> Dictionary:
	assert(takes(done, paid, items, tiers) == items, "tier %d doesn't take %s" % [done, items])
	var after := Inventory.merge(paid, items)
	if remaining(done, after, tiers).is_empty():
		return {"done": done + 1, "paid": {}}
	return {"done": done, "paid": after}


## For a save from before milestones: the tiers whose machines were already built anywhere count as done
## (and every tier below them), so nobody loses a machine they had.
static func implied(built_kinds: Array) -> int:
	var done := 0
	for kind: String in built_kinds:
		done = maxi(done, tier_of(kind))
	return done
