## Suit modules: one fitted at a time in the suit's module slot, each easing one danger and drawing suit
## power, which is air (like the lamp): a share more of breathing used outside. Pure.
class_name Modules
extends RefCounted

## id -> {drain: extra air as a share of breathing, and its effect: chill (share of a gauge's drain let
## through, on the gauges listed in `gauges`), air (air used ×), jet (a boost in the air)}
const DEFS := {
	"heater_coil": {"drain": 0.2, "chill": 0.5, "gauges": ["HEAT", "COOL"]},
	"spore_filter": {"drain": 0.15, "chill": 0.4, "gauges": ["FILTER"]},
	"air_recycler": {"drain": 0.0, "air": 0.75},
	"jump_jet": {"drain": 0.1, "jet": true},
	# Late modules (v11 J10): each a stronger take on an early one.
	"thermal_regulator": {"drain": 0.12, "chill": 0.25, "gauges": ["HEAT", "COOL"]},
	"hazmat_filter": {"drain": 0.1, "chill": 0.2, "gauges": ["FILTER"]},
	"rebreather": {"drain": 0.0, "air": 0.55},
}
## The jump jet: the upward speed it gives (m/s) and the stamina it costs, once per jump.
const JET_SPEED := 7.0
const JET_STAMINA := 15.0


## The share of the reserve's drain let through with `module` fitted, on a body whose gauge is `gauge`.
static func chill(module: String, gauge: String) -> float:
	if module == "" or not DEFS[module].has("chill") or not (DEFS[module].gauges as Array).has(gauge):
		return 1.0
	return float(DEFS[module].chill)


## Air used outside, × this, with `module` fitted: its own draw, less what a recycler saves.
static func air(module: String) -> float:
	if module == "":
		return 1.0
	return float(DEFS[module].get("air", 1.0)) * (1.0 + float(DEFS[module].drain))


static func jets(module: String) -> bool:
	return module != "" and DEFS[module].get("jet", false)


## The module still fitted once the pack is `inv`: none when it's no longer carried.
static func fitted(module: String, inv: Dictionary) -> String:
	return module if module != "" and Inventory.count(inv, module) > 0 else ""


static func valid(v: Variant) -> bool:
	return typeof(v) == TYPE_STRING and (v == "" or DEFS.has(v))
