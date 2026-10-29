## The Ring Station's market: it buys what you bring for credits and sells what you lack at a markup.
## Goods from one world only pay best. Pure.
class_name Trade
extends RefCounted

## item -> price in credits the station pays for one; it sells at MARKUP times that.
const PRICES := {
	"stone": 1, "ice": 1, "iron_ore": 2, "copper_ore": 2, "silica": 1, "sulphur": 2,
	"iron_ingot": 5, "copper_ingot": 5, "glass": 4, "steel": 14, "plate": 3, "wire": 2, "circuit": 12,
	"meteor_iron": 10, "cobalt_ore": 12, "frost_crystal": 9,
	"uranium_ore": 25, "aluminium_ore": 15, "deuterium": 18, "aluminium_ingot": 32, "fuel_rod": 90,
	"hydrogen_cell": 8, "hide": 3, "chitin": 4,
	"queen_gland": 150, "ember_heart": 300, "wyrm_scale": 280,
}
## The station charges this many times what it pays.
const MARKUP := 3
## What it keeps for sale.
const STOCK: Array[String] = ["circuit", "steel", "aluminium_ingot", "fuel_rod", "hydrogen_cell", "glass"]


static func sell(inv: Dictionary, id: String, n: int) -> Variant:
	if not PRICES.has(id) or n <= 0:
		return null
	var paid: Variant = Inventory.pay(inv, {id: n})
	if paid == null:
		return null
	return Inventory.add(paid, "credits", int(PRICES[id]) * n)


static func buy(inv: Dictionary, id: String, n: int) -> Variant:
	if not STOCK.has(id) or n <= 0:
		return null
	var paid: Variant = Inventory.pay(inv, {"credits": int(PRICES[id]) * MARKUP * n})
	if paid == null:
		return null
	return Inventory.add(paid, id, n)
