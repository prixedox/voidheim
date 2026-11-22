## What the planet throws at you at each stage of terraforming: each stage eases an old danger and brings
## a new one, so progress is never "safe now", only "dangerous differently". Warmth ends the cold; the
## rain it brings carries lightning, which seeks whoever stands highest; the lakes rise over low ground;
## life brings tougher fauna. Lightning is announced like meteors: a crackling ring, then the bolt. Pure.
class_name Hazards
extends RefCounted

## In rain at least this heavy, bolts fall near you about every BOLT_EVERY seconds, give or take half,
## each announced BOLT_LEAD seconds ahead. Standing HIGH_GROUND metres above the land around you, every
## bolt seeks you; lower down they fall BOLT_NEAR … BOLT_FAR away.
const BOLT_RAIN := 0.5
const BOLT_EVERY := 9.0
const BOLT_LEAD := 1.5
const HIGH_GROUND := 2.5
const BOLT_NEAR := 8.0
const BOLT_FAR := 30.0
const BOLT_RADIUS := 2.0
const BOLT_DAMAGE := 35.0
## Creatures' health once life takes hold, and once trees grow.
const FAUNA_MOSS := 1.2
const FAUNA_TREES := 1.4


## The dangers a planet at `values` holds, by name.
static func dangers(values: Dictionary) -> Array[String]:
	var out: Array[String] = ["meteors", "dust_storms"]
	if float(values.get("heat", 0.0)) < Cold.ENDS_AT_HEAT:
		out.append("cold")
	if Terraform.reached(values, "rain"):
		out.append("lightning")
	if Terraform.reached(values, "lakes"):
		out.append("floods")
	if Terraform.reached(values, "moss"):
		out.append("tough_fauna")
	return out


## Bolts in weather window `window`: [{at, offset (Vector2 from you, m)}], in order. Each falls at `at`
## where it was announced; one that seeks you falls where you stood (the caller decides, by the ground).
static func bolts(world_seed: int, window: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, window, "bolts"])
	var out := []
	var t := window * VoidWeather.WINDOW + BOLT_LEAD + rng.randf_range(0.0, BOLT_EVERY)
	while t < (window + 1) * VoidWeather.WINDOW:
		out.append({"at": t, "offset": Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(BOLT_NEAR, BOLT_FAR)})
		t += BOLT_EVERY * rng.randf_range(0.5, 1.5)
	return out


## Whether a bolt seeks you, standing `above` metres over the land around.
static func seeks(above: float) -> bool:
	return above >= HIGH_GROUND


## How much tougher creatures are on a planet at `values`.
static func fauna_scale(values: Dictionary) -> float:
	if Terraform.reached(values, "trees"):
		return FAUNA_TREES
	if Terraform.reached(values, "moss"):
		return FAUNA_MOSS
	return 1.0
