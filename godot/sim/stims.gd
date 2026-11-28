## Stims, Valheim's meads: brewed drinks against one of the planet's dangers for a while. One of each kind
## runs at a time; drinking one already running starts it over. Pure.
class_name Stims
extends RefCounted

## id -> {seconds, and its effect: chill (share of the cold or heat let through), air (max air ×),
## stamina (stamina back ×), regen (health a second added)}
const DEFS := {
	"cold_ward": {"seconds": 600.0, "chill": 0.5},
	"deep_breath": {"seconds": 480.0, "air": 1.3},
	"steady": {"seconds": 600.0, "stamina": 1.5},
	"mend": {"seconds": 300.0, "regen": 2.0},
}


static func drink(stims: Dictionary, id: String) -> Dictionary:
	var out := stims.duplicate()
	out[id] = float(DEFS[id].seconds)
	return out


static func step(stims: Dictionary, dt: float) -> Dictionary:
	var out := {}
	for id: String in stims:
		if float(stims[id]) - dt > 0.0:
			out[id] = float(stims[id]) - dt
	return out


## The running stims' combined `effect` (1 for the multipliers, 0 for regen, when none apply).
static func effect(stims: Dictionary, what: String) -> float:
	var v := 0.0 if what == "regen" else 1.0
	for id: String in stims:
		if DEFS[id].has(what):
			v = v + float(DEFS[id][what]) if what == "regen" else v * float(DEFS[id][what])
	return v


static func valid(v: Variant) -> bool:
	if typeof(v) != TYPE_DICTIONARY:
		return false
	for id: Variant in v:
		if typeof(id) != TYPE_STRING or not DEFS.has(id) or typeof(v[id]) != TYPE_FLOAT or float(v[id]) <= 0.0 or float(v[id]) > float(DEFS[id].seconds):
			return false
	return true
