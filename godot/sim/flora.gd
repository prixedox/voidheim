## Life on the planet: none on a dead moon. From the Moss stage, each vegetube (and later tree spreader)
## is a source that greens the ground around it, its reach growing with time; in the last stages life
## spreads over the whole moon on its own. What grows where is a pure function of the sources, the time
## and the planet's values, so nothing but the sources needs saving. Pure.
class_name Flora
extends RefCounted

## Source kind -> {reach (m) when fully grown, seconds to grow to it, stage it needs}
const SOURCES := {
	"vegetube": {"reach": 45.0, "grow": 900.0, "stage": "moss"},
	"tree_spreader": {"reach": 80.0, "grow": 1800.0, "stage": "trees"},
}

## What can grow at each stage, from the first to arrive: moss, grass, shrubs, trees, flowers.
const LAYERS := ["moss", "grass", "shrubs", "trees", "flowers"]
const LAYER_STAGE := {"moss": "moss", "grass": "grass", "shrubs": "grass", "trees": "trees", "flowers": "flowers"}


## A source's reach (metres) after `age` seconds, on a planet at `values`; 0 before its stage.
static func reach(kind: String, age: float, values: Dictionary) -> float:
	var d: Dictionary = SOURCES[kind]
	if not Terraform.reached(values, d.stage):
		return 0.0
	return float(d.reach) * smoothstep(0.0, float(d.grow), age)


## Life everywhere, apart from sources: 0 until Trees, rising to most of the moon at Breathable Air.
static func everywhere(values: Dictionary) -> float:
	return 0.75 * smoothstep(500000.0, 1200000.0, Terraform.ti(values))


## 0 … 1: how alive the ground is at a point. `sources` is [{kind, x, z, age}]; `native` is the world's
## own growth (SolarSystem.native_life), standing in thick stands and clearings of its own.
static func life_at(x: float, z: float, sources: Array, values: Dictionary, native: float = 0.0) -> float:
	var best := maxf(everywhere(values), native * stand(x, z))
	for s: Dictionary in sources:
		var r := reach(s.kind, float(s.age), values)
		if r <= 0.0:
			continue
		var d := Vector2(x - float(s.x), z - float(s.z)).length()
		best = maxf(best, 1.0 - smoothstep(r * 0.55, r, d))
	return best


## Whether a layer of growth (moss, grass, shrubs, trees) can grow on this planet yet.
static func layer_open(layer: String, values: Dictionary) -> bool:
	return Terraform.reached(values, LAYER_STAGE[layer])


## 0.15 … 1: native growth's stands and clearings at a point, the same everywhere for a point.
static func stand(x: float, z: float) -> float:
	var n := sin(x * 0.021 + 1.3) * cos(z * 0.017 - 0.6) + 0.5 * sin((x + z) * 0.043)
	return clampf(0.75 + 0.45 * n, 0.15, 1.0)
