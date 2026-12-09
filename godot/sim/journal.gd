## The journal (J): what a player has done and seen, kept in the character's `stats` (SaveData) and read
## into the journal's pages: goals, logs, a bestiary, recipes, worlds and plain numbers. Pure.
class_name Journal
extends RefCounted

## The journal's pages, in order.
const TABS: Array[String] = ["Goals", "Logs", "Bestiary", "Recipes", "Worlds", "Stats", "Close calls", "Achievements"]

## stat id -> its label on the Stats page, in order. Counters live in `stats` under these ids; per-kind
## counters under "met:<kind>", "killed:<kind>", "mined:<node kind>" and seconds per world under "time:<body>".
const STATS := [
	["played", "Time played"],
	["kills", "Creatures killed"],
	["bosses", "Guardians defeated"],
	["deaths", "Deaths"],
	["mined", "Deposits mined"],
	["crafted", "Things made"],
	["walked", "Distance on foot"],
	["flown", "Distance flown"],
	["meals", "Meals eaten"],
	["close_calls", "Close calls"],
	["finds", "Rare finds"],
	["recovered", "Packs recovered"],
]


## `stats` with `key` raised by `n`. Unknown keys are fine: per-kind counters are made as they come.
static func bump(stats: Dictionary, key: String, n: float = 1.0) -> Dictionary:
	stats[key] = float(stats.get(key, 0.0)) + n
	return stats


## A creature of `kind` seen up close: the bestiary lists it from then on.
static func meet(stats: Dictionary, kind: String) -> Dictionary:
	if not stats.has("met:" + kind):
		stats["met:" + kind] = 1.0
	return stats


## A creature of `kind` killed: counted in its own row and the total (and as a guardian, if a boss).
## v14 Q3: the peers a kill counts for in their journals: everyone who struck it, and whoever struck last
## (0, nobody's blow, is `here`'s: a kill by the world's authority, offline or a host's turret or fall).
static func credited(struck: Array, last: int, here: int) -> Array[int]:
	var out: Array[int] = []
	for id: Variant in struck:
		if not out.has(int(id)):
			out.append(int(id))
	var by := here if last == 0 else last
	if not out.has(by):
		out.append(by)
	return out


static func kill(stats: Dictionary, kind: String, boss: bool = false) -> Dictionary:
	meet(stats, kind)
	bump(stats, "killed:" + kind)
	bump(stats, "kills")
	if boss:
		bump(stats, "bosses")
	return stats


## Whether a save's `stats` is well formed: every value a finite number of at least 0.
static func valid(stats: Variant) -> bool:
	if typeof(stats) != TYPE_DICTIONARY:
		return false
	for k: Variant in stats:
		var v: Variant = (stats as Dictionary)[k]
		if typeof(k) != TYPE_STRING or (typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT) or not is_finite(float(v)) or float(v) < 0.0:
			return false
	return true


## The bestiary's rows, creatures met in the order of Creatures.DEFS: {kind, name, killed, hp, damage,
## drops [item names], traits [what it does], weak [how to beat it]}.
static func bestiary(stats: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for kind: String in Creatures.DEFS:
		if not stats.has("met:" + kind):
			continue
		var def: Dictionary = Creatures.DEFS[kind]
		var drops: PackedStringArray = []
		for item: String in def.get("drops", {}):
			drops.append(Items.display_name(item) if Items.DEFS.has(item) else item)
		out.append({
			"kind": kind, "name": def.name, "killed": int(stats.get("killed:" + kind, 0.0)),
			"hp": float(def.hp), "damage": float(def.damage), "drops": drops,
			"traits": traits(def), "weak": weakness(def),
		})
	return out


## How many kinds of creature there are, and how many the journal has met.
static func bestiary_count(stats: Dictionary) -> Vector2i:
	var met := 0
	for kind: String in Creatures.DEFS:
		if stats.has("met:" + kind):
			met += 1
	return Vector2i(met, Creatures.DEFS.size())


## What a creature does, in a few words each, from its definition.
static func traits(def: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	if def.get("night_only", false):
		out.append("hunts only at night")
	if def.get("flies", false):
		out.append("glides and dives")
	if def.get("burrower", false):
		out.append("tunnels under the ground")
	if def.get("lurk", false):
		out.append("lies hidden until you are close")
	if def.has("spit"):
		out.append("spits globs from range")
	if def.get("pack", false):
		out.append("hunts in packs")
	if def.get("thief", false):
		out.append("steals from dropped packs")
	if def.has("burst"):
		out.append("bursts when it dies")
	if float(def.get("armor", 0.0)) > 0.0:
		out.append("armoured")
	if out.is_empty():
		out.append("charges and bites")
	return out


## How to beat a creature, read from what it does: the counter to its strongest trait first.
static func weakness(def: Dictionary) -> String:
	if def.has("burst"):
		return "Kill it from range or step back as it falls: its burst hurts all near."
	if def.has("spit"):
		return "Step aside after its wind-up: the glob lands where you stood."
	if def.get("flies", false):
		return "Bolts bring it down; strike as it ends its dive."
	if def.get("burrower", false):
		return "Wait for it to surface, then strike before it dives again."
	if def.get("lurk", false):
		return "Watch the ground; back off as it heaves up and hit it after."
	if def.get("thief", false):
		return "It never fights: corner it to get back what it took."
	if float(def.get("armor", 0.0)) >= 10.0:
		return "Heavy blows get through its plates; light swings barely do."
	if def.get("pack", false):
		return "Fight with your back to rock so they come one at a time."
	if float(def.windup) >= 0.7:
		return "Its wind-up is slow: dodge or block, then hit back."
	return "Block its bite with a shield, then strike."


## Recipe rows matching `search` (in its name, what it makes or takes; empty matches all), in the order of
## Recipes.DEFS: {id, name, station, level, in "2 Plate, 1 Wire", tier (milestone tier that opens it, 0
## open), locked (that tier not reached with `done` tiers finished)}.
static func recipes(search: String, done: int) -> Array[Dictionary]:
	var q := search.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for id: String in Recipes.DEFS:
		var r: Dictionary = Recipes.DEFS[id]
		var made: String = r.out.keys()[0]
		var name := Items.display_name(made) if Items.DEFS.has(made) else made
		var takes: PackedStringArray = []
		for item: String in r.in:
			takes.append("%d %s" % [int(r.in[item]), Items.display_name(item) if Items.DEFS.has(item) else item])
		var line := ", ".join(takes)
		if q != "" and not (name.to_lower().contains(q) or line.to_lower().contains(q) or String(r.station).contains(q)):
			continue
		var tier := Milestones.recipe_tier_of(id)
		out.append({"id": id, "name": name, "station": r.station, "level": int(r.get("level", 1)), "in": line, "tier": tier, "locked": tier > done})
	return out


## Where a recipe is made, as the journal says it.
static func station_name(station: String) -> String:
	return "anywhere (suit)" if station == "suit" else station.replace("_", " ")


## World rows: every world visited, the one you're on first: {body, name, stage (its terraform stage's
## name), hours (played there)}. `planets` maps body -> its terraform values.
static func worlds(here: String, planets: Dictionary, stats: Dictionary) -> Array[Dictionary]:
	var bodies: Array[String] = [here]
	for b: String in planets:
		if b != here:
			bodies.append(b)
	var out: Array[Dictionary] = []
	for b in bodies:
		var values: Dictionary = planets.get(b, {})
		var stage := Terraform.STAGES[Terraform.stage_index(values)] as Array if not values.is_empty() else Terraform.STAGES[0] as Array
		out.append({"body": b, "name": SolarSystem.BODIES[b].name if SolarSystem.BODIES.has(b) else b, "stage": stage[1], "hours": float(stats.get("time:" + b, 0.0)) / 3600.0})
	return out


## A stat's value as the Stats page shows it.
static func shown(id: String, stats: Dictionary) -> String:
	var v := float(stats.get(id, 0.0))
	match id:
		"played":
			return "%d h %02d min" % [int(v / 3600.0), int(fmod(v, 3600.0) / 60.0)]
		"walked", "flown":
			return "%.1f km" % (v / 1000.0) if v >= 1000.0 else "%d m" % int(v)
		_:
			return str(int(v))


## v13 Z2, near misses become stories: coming back into air with under CLOSE_SHARE of the suit's air left is
## a close call, said on the HUD and written into `stats` as "call:<body>:<metres out>" = seconds of air
## left; the KEEP_CALLS closest are kept for the journal's Close calls page.
const CLOSE_SHARE := 0.10
const KEEP_CALLS := 5


## Whether coming back with `share` (0 … 1) of the suit's air at its lowest was a close call.
static func close_call(share: float) -> bool:
	return share > 0.0 and share < CLOSE_SHARE


## `stats` with a close call on `body`, `far` metres out at the farthest, back with `air` seconds left:
## counted, and kept if it is among the KEEP_CALLS closest.
static func record_call(stats: Dictionary, body: String, far: float, air: float) -> Dictionary:
	bump(stats, "close_calls")
	var key := "call:%s:%d" % [body, roundi(far)]
	stats[key] = minf(float(stats.get(key, INF)), maxf(air, 0.0))
	var kept := calls(stats)
	for c: Dictionary in kept.slice(KEEP_CALLS):
		stats.erase(c.key)
	return stats


## The close calls kept, closest first: [{key, body, far, air}].
static func calls(stats: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: String in stats:
		var parts := k.split(":")
		if parts.size() == 3 and parts[0] == "call":
			out.append({"key": k, "body": parts[1], "far": float(parts[2]), "air": float(stats[k])})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.air < b.air or (a.air == b.air and a.far > b.far))
	return out


## How a close call is told: "Made it back with 0:07 of air".
static func call_line(air: float) -> String:
	var s := maxi(0, floori(air))
	return "Made it back with %d:%02d of air" % [s / 60, s % 60]
