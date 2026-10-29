## Cargo rockets between worlds, Factorio-style: a landing pad sends what belts bring it to the pad of
## another body, burning hydrogen cells for the trip; the cargo lands after the trip's time and leaves
## the pad onto belts there. Shipments in flight live in the save, so they arrive even when you're
## elsewhere. Pure.
class_name Logistics
extends RefCounted

## A rocket carries this many items at most (hydrogen cells for its own fuel not counted).
const CAPACITY := 120
## A pad launches once this much waits, or after WAIT seconds with anything aboard.
const FULL_LOAD := 60
const WAIT := 180.0
## Hydrogen in one cell (matches what ship tanks take).
const H2_PER_CELL := 500.0


## Cells a rocket burns from one body to another.
static func cells_for(from: String, to: String) -> int:
	return ceili(SolarSystem.trip_fuel(from, to) / H2_PER_CELL)


## Try to launch from a pad (a factory machine dict): with fuel aboard and a full load, or anything after
## the wait. Takes the cargo and the fuel out of the pad; returns the shipment, or null.
static func try_launch(pad: Dictionary, from: String, to: String, now: float, waited: float) -> Variant:
	var held: Dictionary = pad.input
	var cells := cells_for(from, to)
	if Inventory.count(held, "hydrogen_cell") < cells:
		return null
	var cargo := {}
	var n := 0
	for id: String in held:
		if id == "hydrogen_cell":
			continue
		var take := mini(int(held[id]), CAPACITY - n)
		if take > 0:
			cargo[id] = take
			n += take
	if n == 0 or (n < FULL_LOAD and waited < WAIT):
		return null
	var after: Dictionary = Inventory.pay(held, cargo)
	pad.input = Inventory.pay(after, {"hydrogen_cell": cells})
	return {"from": from, "to": to, "items": cargo, "arrive_at": now + SolarSystem.trip_seconds(from, to)}


## Land a shipment on a pad: its cargo waits there to go out onto belts.
static func deliver(shipment: Dictionary, pad: Dictionary) -> void:
	pad.output = Inventory.merge(pad.output, shipment.items)
