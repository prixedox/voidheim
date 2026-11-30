## Ranged weapons: a caster in the "ranged" slot fires bolts carried in the pack, which fly fast and drop
## with gravity, so a far shot is aimed high. Pure.
class_name Ranged
extends RefCounted

## Bolt kind -> how hard it hits, against the caster's own damage. The best carried is fired.
const BOLTS := {"iron_bolt": 1.0, "titanium_bolt": 1.6, "shock_bolt": 2.2}
## Muzzle speed (m/s), the drop's gravity (m/s²), and how far a bolt flies before it's spent (m).
const SPEED := 60.0
const GRAVITY := 9.0
const REACH := 90.0
## Seconds between shots, and the stamina each draws.
const COOLDOWN := 0.8
const STAMINA := 6.0


## The bolt to fire from `inv`: the hardest-hitting carried, or "".
static func best_bolt(inv: Dictionary) -> String:
	var pick := ""
	for id: String in BOLTS:
		if Inventory.count(inv, id) > 0 and (pick == "" or float(BOLTS[id]) > float(BOLTS[pick])):
			pick = id
	return pick


## Where a bolt fired from `from` along `dir` (unit) is after `t` seconds.
static func flight(from: Vector3, dir: Vector3, t: float) -> Vector3:
	return from + dir * SPEED * t + Vector3.DOWN * 0.5 * GRAVITY * t * t
