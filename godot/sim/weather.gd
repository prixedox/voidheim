## Weather: whether it rains or a dust storm blows, decided per window of time from the seed, so nothing
## needs saving and every player in a world sees the same sky. Rain needs a terraformed planet: none
## before First Rain, then more often as the air gets wetter. Dust storms are the dry world's: rarer once
## it rains. Pure.
class_name VoidWeather
extends RefCounted

## Weather holds for windows this long (seconds).
const WINDOW := 240.0
## Rain eases in and out over this long at a window's edges (seconds).
const FADE := 30.0


## 0 … 1: how often it rains at this stage of the planet.
static func rain_chance(values: Dictionary) -> float:
	if not Terraform.reached(values, "rain"):
		return 0.0
	return lerpf(0.25, 0.45, smoothstep(18000.0, 220000.0, Terraform.ti(values)))


## 0 … 1: how hard it is raining at `time` (seconds since the first dawn).
static func rain(world_seed: int, time: float, values: Dictionary) -> float:
	var window := floori(time / WINDOW)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, window])
	if rng.randf() >= rain_chance(values):
		return 0.0
	var into := time - window * WINDOW
	return smoothstep(0.0, FADE, into) * smoothstep(WINDOW, WINDOW - FADE, into)


## Dust storms: a window brings one with this chance (STORM_CHANCE_WET once it rains), never in the first
## STORM_GRACE seconds of a world, which are for learning, and never in a window that rains.
const STORM_CHANCE := 0.12
const STORM_CHANCE_WET := 0.04
const STORM_GRACE := 1200.0
## The warning comes this long before a storm (seconds); it eases in and out over STORM_FADE.
const STORM_WARNING := 30.0
const STORM_FADE := 20.0
## In a full storm: how far you can see (m), how much faster the suit uses air outside, and what share of
## their sight creatures keep.
const STORM_SIGHT := 30.0
const STORM_AIR := 2.0
const STORM_CREATURE_SIGHT := 0.35
## Share of solar output a full storm's dust takes away.
const STORM_SOLAR_LOSS := 0.7
## A storm's dust lies low: a ship this high (m above the ground) flies over it into clear sun, and the
## dust thins linearly across the STORM_TOP_BAND below that.
const STORM_TOP := 220.0
const STORM_TOP_BAND := 80.0


## Share (0 … 1) of full sun a solar panel gets at `daylight` with a storm blowing at `storm` (0 … 1):
## the dust over it cuts STORM_SOLAR_LOSS of it at full strength. Base and ship panels alike.
static func sunlight(daylight: float, storm_strength: float) -> float:
	return daylight * (1.0 - STORM_SOLAR_LOSS * clampf(storm_strength, 0.0, 1.0))


## The storm strength a ship `altitude` m above the ground flies in: the full storm low down, none from
## STORM_TOP up (it is above the dust), thinning across the band below it.
static func storm_at_altitude(storm_strength: float, altitude: float) -> float:
	return storm_strength * clampf((STORM_TOP - altitude) / STORM_TOP_BAND, 0.0, 1.0)


## Whether window number `window` brings a dust storm.
static func storm_window(world_seed: int, window: int, values: Dictionary) -> bool:
	if window * WINDOW < STORM_GRACE:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, window, "storm"])
	var chance := STORM_CHANCE_WET if Terraform.reached(values, "rain") else STORM_CHANCE
	return rng.randf() < chance and rain(world_seed, (window + 0.5) * WINDOW, values) == 0.0


## The first storm window, from `window` on, whose middle falls in full daylight on `body` (v14 V4: a world
## whose sun runs low, Rime, has no sun a third of the way through its day); -1 if none in `reach` windows.
static func storm_by_day(world_seed: int, values: Dictionary, body: String, window := 0, reach := 2000) -> int:
	for w in range(window, window + reach):
		if storm_window(world_seed, w, values) and SkyCycle.daylight_at((w + 0.5) * WINDOW, body, float(values.get("heat", 0.0))) >= 0.95:
			return w
	return -1


## 0 … 1: how hard a dust storm blows at `time`.
static func storm(world_seed: int, time: float, values: Dictionary) -> float:
	var window := floori(time / WINDOW)
	if not storm_window(world_seed, window, values):
		return 0.0
	var into := time - window * WINDOW
	return smoothstep(0.0, STORM_FADE, into) * smoothstep(WINDOW, WINDOW - STORM_FADE, into)


## Seconds until the next dust storm starts, if it is within STORM_WARNING; 0 during one; INF otherwise.
static func storm_in(world_seed: int, time: float, values: Dictionary) -> float:
	var window := floori(time / WINDOW)
	if storm_window(world_seed, window, values):
		return 0.0
	var left := (window + 1) * WINDOW - time
	return left if left <= STORM_WARNING and storm_window(world_seed, window + 1, values) else INF


## 0 … 1: how much dust hangs in the air: rising through the warning, then the storm itself.
static func dust(world_seed: int, time: float, values: Dictionary) -> float:
	var lead := storm_in(world_seed, time, values)
	var gathering := 0.0 if lead == INF or lead == 0.0 else 0.3 * (1.0 - lead / STORM_WARNING)
	return maxf(gathering, storm(world_seed, time, values))


## v12: what a storm window brings on each world. The same windows and strengths as the dust storm, seen
## and named by the world's ground: Outhold's dust, Cinder's ash and embers, Rime's blizzard, the Belt's
## micro-meteor showers (no air to blow, so grit falls from orbit instead).
const STORM_KINDS := {"lava": "ash", "frost": "blizzard", "shard": "meteor"}
const STORM_NAMES := {"dust": "Dust storm", "ash": "Ash storm", "blizzard": "Blizzard", "meteor": "Micro-meteor shower"}
## The haze each kind closes the view in with (multiplied by the world's own cast like the rest of the sky).
const STORM_TINTS := {
	"dust": Color(0.7, 0.52, 0.36),
	"ash": Color(0.36, 0.33, 0.32),
	"blizzard": Color(0.88, 0.92, 0.98),
	"meteor": Color(0.05, 0.05, 0.08),
}


## The storm kind of a world whose ground is `ground` ("lava", "frost", "shard", "spore", "" …); a void
## body always gets the meteor shower.
static func storm_kind(ground: String, void_body: bool = false) -> String:
	if void_body:
		return "meteor"
	return STORM_KINDS.get(ground, "dust")


static func storm_name(kind: String) -> String:
	return STORM_NAMES.get(kind, "Dust storm")


static func storm_tint(kind: String) -> Color:
	return STORM_TINTS.get(kind, STORM_TINTS.dust)


## 0 … 1: how hard the wind gusts at `time` within a storm: two slow beats that sometimes line up, so the
## grit surges every few seconds and now and then hard. The same on every copy (only the clock).
static func gust(time: float) -> float:
	var a := 0.5 + 0.5 * sin(time * 0.9)
	var b := 0.5 + 0.5 * sin(time * 0.37 + 1.3)
	return clampf(a * b * 1.4, 0.0, 1.0)


## How much snow lies on a frost world's ground in a blizzard of `strength` (0 … 1): it comes and goes
## with the storm's own fade.
static func snow_cover(kind: String, strength: float) -> float:
	return 0.6 * clampf(strength, 0.0, 1.0) if kind == "blizzard" else 0.0


## v14 X4: how thick snow lies on the tops of what you build on a frost world (0 … 1): a thin layer
## always, as on its flats, thickening as a blizzard of `strength` blows. Nothing elsewhere.
static func settled_snow(kind: String, strength: float) -> float:
	return 0.45 + 0.55 * clampf(strength, 0.0, 1.0) if kind == "blizzard" else 0.0


## v14 Z4: how much of a flat top that snow of thickness `cover` (settled_snow) hides, 0 … 1: the thin layer
## between storms lies in drifts with the panel showing between them (so a pale roof reads as snowed on,
## not just paler), a full blizzard buries it.
static func snow_share(cover: float) -> float:
	return 0.0 if cover <= 0.0 else lerpf(0.65, 1.0, smoothstep(0.45, 1.0, cover))


## Seconds between distant lightning flashes in rain of `strength` (INF when too light for thunder).
static func flash_gap(strength: float) -> float:
	if strength < 0.5:
		return INF
	return lerpf(14.0, 5.0, (strength - 0.5) / 0.5)
