## Weather: whether it rains, decided per window of time from the seed, so nothing needs saving and every
## player in a world sees the same sky. Rain needs a terraformed planet: none before First Rain, then
## more often as the air gets wetter. Pure.
class_name Weather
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
