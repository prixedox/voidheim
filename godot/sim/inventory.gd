## Inventory maths over {item id: count}. Pure: every function returns a new dictionary or a value.
class_name Inventory
extends RefCounted


static func count(inv: Dictionary, id: String) -> int:
	return int(inv.get(id, 0))


static func add(inv: Dictionary, id: String, n: int) -> Dictionary:
	assert(Items.exists(id), "unknown item %s" % id)
	assert(n >= 0, "adding a negative count of %s" % id)
	var out := inv.duplicate()
	out[id] = count(inv, id) + n
	return out


## Every item and count in `cost` is held.
static func can_afford(inv: Dictionary, cost: Dictionary) -> bool:
	for id: String in cost:
		if count(inv, id) < int(cost[id]):
			return false
	return true


## The inventory with `cost` taken out, or null if it isn't all there.
static func pay(inv: Dictionary, cost: Dictionary) -> Variant:
	if not can_afford(inv, cost):
		return null
	var out := inv.duplicate()
	for id: String in cost:
		var left := count(inv, id) - int(cost[id])
		if left == 0:
			out.erase(id)
		else:
			out[id] = left
	return out


static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	for id: String in b:
		out[id] = count(out, id) + int(b[id])
	return out


static func total_weight(inv: Dictionary) -> float:
	var w := 0.0
	for id: String in inv:
		w += Items.weight(id) * int(inv[id])
	return w
