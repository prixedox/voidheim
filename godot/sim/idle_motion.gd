## Small motions that make a still body look alive, and a flame look like fire: a sleeper's breathing and
## turning over, a floater's slow drift pose, and a jet flame's flicker. All are functions of time, so
## every copy in co-op shows the same from the same clock. Pure.
class_name IdleMotion
extends RefCounted

## One breath asleep (s): slow and deep.
const SLEEP_BREATH := 4.6
## How much a sleeping chest swells at the top of a breath (a share of the body's height off the bed).
const BREATH_SWELL := 0.025
## A sleeper turns over about this often (s), easing onto a side over TURN_SECONDS.
const TURN_EVERY := 38.0
const TURN_SECONDS := 2.6
## How far onto a side a sleeper rolls (rad): a little past a quarter turn would face the mattress.
const TURN_ROLL := 0.55
## A floater leans into its drift: this much pitch (rad) per m/s of drift along where it faces, at most FLOAT_LEAN.
const FLOAT_LEAN_PER_MS := 0.07
const FLOAT_LEAN := 0.6
## And sways slowly, a loose body in no gravity (rad).
const FLOAT_SWAY := 0.12


## A sleeper's breath at `t` seconds: 0 at the bottom, 1 at the top, the draw in shorter than the sigh out.
static func breath(t: float) -> float:
	var phase := fposmod(t, SLEEP_BREATH) / SLEEP_BREATH
	if phase < 0.4:
		return smoothstep(0.0, 0.4, phase)
	return 1.0 - smoothstep(0.4, 1.0, phase)


## Which side a sleeper lies on after its `turn`-th turn (seeded, so two sleepers differ): -1 left,
## 0 back, 1 right. Never the same twice running, and always back to the back before the other side.
static func side(turn: int, seed: int) -> int:
	var sides := [0, 1, 0, -1] if seed % 2 == 0 else [0, -1, 0, 1]
	return sides[posmod(turn, sides.size())]


## A sleeper's roll (rad, + to its right) `t` seconds after lying down: it lies on its back a while, then
## turns over now and then, easing from side to side.
static func sleep_roll(t: float, seed: int) -> float:
	if t <= 0.0:
		return 0.0
	var turn := int(floor(t / TURN_EVERY))
	var into := t - float(turn) * TURN_EVERY
	var from := float(side(turn - 1, seed)) if turn > 0 else 0.0
	var to := float(side(turn, seed))
	return lerpf(from, to, smoothstep(0.0, TURN_SECONDS, into)) * TURN_ROLL


## A floater's pose: {pitch, roll} (rad) at `t` s, leaning into `forward_drift` (m/s along where it faces,
## + ahead) and swaying slowly about it.
static func float_pose(t: float, forward_drift: float) -> Dictionary:
	var lean := clampf(forward_drift * FLOAT_LEAN_PER_MS, -FLOAT_LEAN, FLOAT_LEAN)
	return {
		"pitch": lean + FLOAT_SWAY * sin(t * 0.7),
		"roll": FLOAT_SWAY * 0.8 * sin(t * 0.53 + 1.3),
	}


## A flame's brightness at `t` s, about 1: a few sines out of step, so it never repeats by eye. Within
## 0.7 … 1.3.
static func flicker(t: float) -> float:
	var f := 0.16 * sin(t * 31.0) + 0.09 * sin(t * 53.0 + 1.1) + 0.05 * sin(t * 97.0 + 2.3)
	return clampf(1.0 + f, 0.7, 1.3)
