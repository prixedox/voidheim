## On-foot movement with weight: speed changes take a moment, turns are arcs, and a sharp reversal
## brakes before pivoting instead of spinning at speed.
## shortcut: a copy of FootMotor.planar from the shared engine (../engine); Outhold can't take the
## engine subtree while six class names clash (Combat, Player, Rain, Settings, Synth, Weather).
## Replace this file with the engine's FootMotor once they are renamed.
class_name Stride
extends RefCounted

## About 0.3 s from standing to a walk-speed run.
const ACCEL := 16.0
const DECEL := 22.0
## How fast the direction of travel swings round (radians per second).
const TURN_RATE := 8.0
## Reversing sharper than this brakes first and pivots once nearly stopped.
const PIVOT_ANGLE := 2.4
## Below this (m/s) you step off straight in the new direction.
const PIVOT_SPEED := 1.0


## Next horizontal velocity toward `wish_dir` (length 0..1) * `top_speed`.
static func planar(flat: Vector3, wish_dir: Vector3, top_speed: float, dt: float) -> Vector3:
	var target := wish_dir.length() * top_speed
	if target == 0.0:
		return flat.move_toward(Vector3.ZERO, DECEL * dt)
	var want := wish_dir.normalized()
	var speed_now := flat.length()
	if speed_now < PIVOT_SPEED:
		return want * move_toward(speed_now, target, ACCEL * dt)
	var heading := flat / speed_now
	var angle := heading.signed_angle_to(want, Vector3.UP)
	if absf(angle) > PIVOT_ANGLE:
		return heading * move_toward(speed_now, 0.0, DECEL * dt)
	heading = heading.rotated(Vector3.UP, clampf(angle, -TURN_RATE * dt, TURN_RATE * dt))
	return heading * move_toward(speed_now, target, (ACCEL if target > speed_now else DECEL) * dt)
