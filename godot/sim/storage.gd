## Chests in your base as one store, Valheim's "craft from containers" and Satisfactory's dimensional
## depot: building and crafting take from your pack first, then from the chests in reach, nearest first.
## Pure.
class_name Storage
extends RefCounted

## Chests this close to you (metres) feed what you build and craft: the size of a base.
const REACH := 25.0


## What a cost takes from each chest, after the pack has given what it holds: {chest: {item: n}}, empty when
## the pack covers it, or null when pack and chests together fall short. `chests` is [[chest, {item: n}], …] (a chest by its cell or key),
## nearest first.
static func draw(cost: Dictionary, pack: Dictionary, chests: Array) -> Variant:
	var out := {}
	for id: String in cost:
		var short := int(cost[id]) - Inventory.count(pack, id)
		for chest: Array in chests:
			if short <= 0:
				break
			var n := mini(short, Inventory.count(chest[1], id))
			if n > 0:
				var from: Dictionary = out.get(chest[0], {})
				from[id] = n
				out[chest[0]] = from
				short -= n
		if short > 0:
			return null
	return out


## The chests of `factory` within REACH of `at` (x, z) on every storey, nearest first:
## [[key, {item: n}], …], keyed like their pieces ("fac:x:z", "fac:x:z:1" up a storey).
static func near(factory: Factory, at: Vector2) -> Array:
	var found := []
	var storeys := factory.storeys()
	for level: int in storeys:
		var f: Factory = storeys[level]
		for cell: Vector2i in f.machines:
			if Factory.is_store(f.machines[cell].kind):
				var d := VoidBuild.cell_centre(cell).distance_to(at)
				if d <= REACH:
					found.append([d + level * 0.001, VoidBuild.at_level("fac:%d:%d" % [cell.x, cell.y], level), f.machines[cell].input])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return found.map(func(e: Array) -> Array: return [e[1], e[2]])


## Pack and chests counted together, for showing what can be made.
static func pooled(pack: Dictionary, chests: Array) -> Dictionary:
	var all := pack
	for chest: Array in chests:
		all = Inventory.merge(all, chest[1])
	return all


## Quick-stack: everything in the pack of a kind the chest already holds, except gear (tools and suits
## stay on you).
static func matching(pack: Dictionary, chest: Dictionary) -> Dictionary:
	var out := {}
	for id: String in pack:
		if chest.has(id) and int(pack[id]) > 0 and not Gear.is_gear(id):
			out[id] = int(pack[id])
	return out


## Everything in the pack but gear and meals: what you unload after a trip.
static func unload(pack: Dictionary) -> Dictionary:
	var out := {}
	for id: String in pack:
		if int(pack[id]) > 0 and not Gear.is_gear(id) and not Food.DEFS.has(id):
			out[id] = int(pack[id])
	return out


## As many of `items` as `held` has: what a chest can really give when asked for more than it holds.
static func clamp_to(items: Dictionary, held: Dictionary) -> Dictionary:
	var out := {}
	for id: String in items:
		var n := mini(int(items[id]), Inventory.count(held, id))
		if n > 0:
			out[id] = n
	return out


## Whether `v` is a well-formed {item id: count} from a guest: known items, whole positive counts.
static func valid_items(v: Variant) -> bool:
	if typeof(v) != TYPE_DICTIONARY:
		return false
	for id: Variant in v:
		var n: Variant = v[id]
		if typeof(id) != TYPE_STRING or not Items.exists(id):
			return false
		if typeof(n) != TYPE_INT and typeof(n) != TYPE_FLOAT:
			return false
		if float(n) != floorf(float(n)) or float(n) < 1.0 or float(n) > 1000000.0:
			return false
	return true
