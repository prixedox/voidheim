## Meteor showers: rare, at night, decided per weather window from the seed. Each impact is announced
## LEAD seconds ahead by a streak and a glowing ring on the ground, so a pilot who moves is never hit;
## one who stands still sometimes is, because every AIMED_EVERY-th impact falls where they stood when it
## was announced. Impacts leave meteoric iron. Pure.
class_name Meteors
extends RefCounted

## Of the windows whose middle falls at night, this share bring a shower; none in a world's first GRACE
## seconds.
const CHANCE := 0.18
const GRACE := 2400.0
const LEAD := 4.0
## Impacts come this far apart in a shower, give or take half (seconds).
const EVERY := 7.0
const AIMED_EVERY := 3
## Where unaimed impacts land: this near and far from you (m).
const NEAR := 5.0
const FAR := 22.0
## Blast radius (m) and the damage at its heart, falling to nothing at its edge.
const RADIUS := 3.0
const DAMAGE := 45.0
## A big base is a big target: each impact falls on one of its machines instead with this chance per
## machine, never above BASE_MAX (both times a kept world's pressure, see Pressure).
const BASE_PER_MACHINE := 0.015
const BASE_MAX := 0.35
## Iron lumps lying about at once, at most (about two showers' worth): a long session's showers would
## otherwise leave them piling up for good wherever you were (v14 PT17). Past it the oldest goes.
const MAX_CHUNKS := 64


## Whether window number `window`'s middle falls at night on `body`, whose nights its `heat` shortens
## (Rime, see SolarSystem.night): the `night` that shower takes.
static func at_night(window: int, body: String, heat: float = 0.0) -> bool:
	return SkyCycle.daylight_at((window + 0.5) * VoidWeather.WINDOW, body, heat) < 0.05


## Whether window number `window` brings a shower; `night` is whether its middle falls at night. A kept
## world's `pressure` (see Pressure) makes showers likelier.
static func shower(world_seed: int, window: int, night: bool, pressure: float = 1.0) -> bool:
	if not night or window * VoidWeather.WINDOW < GRACE:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, window, "meteors"])
	return rng.randf() < CHANCE * pressure


## A shower's impacts: [{at (seconds since the first dawn), aimed, offset (Vector2 from you, m)}], in order.
## Each lands at `at`; its warning goes up LEAD seconds before.
static func impacts(world_seed: int, window: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, window, "impacts"])
	var out := []
	var t := window * VoidWeather.WINDOW + LEAD + rng.randf_range(0.0, EVERY)
	var n := 0
	while t < (window + 1) * VoidWeather.WINDOW:
		n += 1
		var angle := rng.randf_range(0.0, TAU)
		var aimed := n % AIMED_EVERY == 0
		out.append({"at": t, "aimed": aimed, "offset": Vector2.ZERO if aimed else Vector2.from_angle(angle) * rng.randf_range(NEAR, FAR)})
		t += EVERY * rng.randf_range(0.5, 1.5)
	return out


## The chance an impact falls on the base instead of around you, with `machines` machines a meteor can
## knock out.
static func base_chance(machines: int, pressure: float = 1.0) -> float:
	return minf(BASE_PER_MACHINE * machines * pressure, BASE_MAX)


## Whether the impact landing at `at` falls on the base, fixed by the seed.
static func at_base(world_seed: int, at: float, machines: int, pressure: float = 1.0) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, at, "base"])
	return rng.randf() < base_chance(machines, pressure)


## Damage from an impact `distance` metres away.
static func damage_at(distance: float) -> float:
	return DAMAGE * clampf(1.0 - distance / RADIUS, 0.0, 1.0)


## How many of the oldest lumps go when `lying` lie about (none up to MAX_CHUNKS).
static func chunks_over(lying: int) -> int:
	return maxi(0, lying - MAX_CHUNKS)
