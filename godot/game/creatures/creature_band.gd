## Creatures that came together and act together: a crawler pack that circles its prey and sends one in
## at a time, or a grazer herd that bolts as one.
class_name CreatureBand
extends RefCounted

var members: Array[Creature] = []
## The pack member allowed in to strike now, or null; and when the next may go (seconds, engine clock),
## so the pilot gets a breath between darts.
var darter: Creature = null
var _last: Creature = null
var _free_at := 0.0


## Whether `c` may dart in now; the first to ask once the last darter is done and the gap has passed gets
## the turn, preferring anyone over the one who went last.
func may_dart(c: Creature) -> bool:
	if darter == c:
		return true
	if is_instance_valid(darter) and darter.state in [Creature.State.CHASE, Creature.State.WINDUP, Creature.State.RECOVER]:
		return false
	var hunting := members.filter(func(m: Creature) -> bool: return is_instance_valid(m) and m.state == Creature.State.CHASE)
	if hunting.size() > 1 and (_now() < _free_at or c == _last):
		return false
	darter = c
	return true


## `c` struck (or was knocked out of it): the turn passes after the gap.
func done(c: Creature) -> void:
	if darter != c:
		return
	darter = null
	_last = c
	_free_at = _now() + Creatures.DART_GAP


## One of the herd was struck: the rest still grazing bolt with it.
func scatter(from: Creature) -> void:
	for m in members:
		if m != from and is_instance_valid(m) and m.state == Creature.State.WANDER:
			m.bolt()


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
