## Beds: where you wake after a fall, and sleeping through the night. Pure.
class_name Rest
extends RefCounted

## Comfort, Valheim's: each kind of thing that makes a room a home counts once. A room's comfort is 1 plus
## the kinds in it; Rested lasts longer the more comfortable the room you rested in.
const KINDS := {"bed": "bed", "chair": "seat", "table": "table", "lamp": "light", "shelf": "storage", "rug": "floor",
	"crystal_display": "curio", "meteor_display": "curio", "heater": "warmth",
	"trophy_mount": "trophy", "gear_rack": "armoury", "map_table": "study", "hydro_shelf": "garden",
	"relic_display": "relic", "aquarium": "life"}
## Rested: REST_BASE seconds plus REST_PER_COMFORT a level; stamina comes back REST_STAMINA times as fast
## and health heals REST_REGEN a second more.
const REST_BASE := 240.0
const REST_PER_COMFORT := 60.0
const REST_STAMINA := 1.5
const REST_REGEN := 0.5
## Resting in a room this comfortable this long, awake, makes you Rested; sleeping does at once.
const REST_COMFORT := 2
const REST_SECONDS := 20.0


## The comfort of a room holding devices of `kinds`.
static func comfort(kinds: Array) -> int:
	var seen := {}
	for k: String in kinds:
		if KINDS.has(k):
			seen[KINDS[k]] = true
	return 1 + seen.size()


static func rested_for(level: int) -> float:
	return REST_BASE + REST_PER_COMFORT * level


## The most comfortable room there is: one of every kind.
static func max_comfort() -> int:
	return comfort(KINDS.keys())


## Whether a save's Rested is one the game could give: [seconds left, comfort it was earned at].
static func valid(v: Variant) -> bool:
	if typeof(v) != TYPE_ARRAY or (v as Array).size() != 2 or (v as Array).any(func(x: Variant) -> bool: return typeof(x) != TYPE_FLOAT):
		return false
	var left := float(v[0])
	var level := float(v[1])
	return level == floorf(level) and level >= 0.0 and level <= max_comfort() and left >= 0.0 and left <= rested_for(int(level))


## Daylight a night's sleep wakes you at.
const WAKE_LIGHT := 0.4
## Too light to sleep above this.
const SLEEP_DARK := 0.2


static func can_sleep(t: float, body: String, heat: float = 0.0) -> bool:
	return SkyCycle.daylight_at(t, body, heat) <= SLEEP_DARK


## The sky time a sleep begun at `t` wakes at: the morning's first light of WAKE_LIGHT (`heat` as in
## SkyCycle.daylight_at: a thawing Rime's mornings come sooner).
static func wake_at(t: float, body: String, heat: float = 0.0) -> float:
	var at := t
	while SkyCycle.daylight_at(at, body, heat) < WAKE_LIGHT and at < t + SkyCycle.DAY_SECONDS:
		at += 5.0
	return at
