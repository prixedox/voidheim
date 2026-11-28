## Keeping a finished world alive: once the last goal is met the planet pushes back harder each day you
## hold it, up to a ceiling: more meteor showers, and dust storms that knock power machines offline.
## Nothing is destroyed; everything it knocks out is repaired as before. Pure.
class_name Pressure
extends RefCounted

## Pressure grows this much per day kept, up to MAX.
const PER_DAY := 0.1
const MAX := 2.0
## A storm after the ending knocks one power machine offline with this chance times the pressure, up to
## STORM_WEAR_MAX.
const STORM_WEAR := 0.25
const STORM_WEAR_MAX := 0.6


## Which day of keeping the world alive it is at sky time `now`, the ending reached at `kept_since`
## (day 1 is the day of the ending); 0 before the ending (`kept_since` -1).
static func days(kept_since: float, now: float) -> int:
	if kept_since < 0.0:
		return 0
	return floori((now - kept_since) / SkyCycle.DAY_SECONDS) + 1


## How hard the planet pushes on day `day` of keeping it (1 before the ending).
static func of(day: int) -> float:
	return minf(1.0 + PER_DAY * day, MAX)


## Whether the storm of weather window `window` knocks a power machine offline at `pressure`, fixed by
## the seed.
static func storm_wears(world_seed: int, window: int, pressure: float) -> bool:
	if pressure <= 1.0:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, window, "storm_wear"])
	return rng.randf() < minf(STORM_WEAR * pressure, STORM_WEAR_MAX)
