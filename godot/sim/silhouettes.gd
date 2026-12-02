## v13 Z1, silhouettes in the grey: far off, the landmarks, wrecks, lairs and each region's signature place
## read as dark shapes against the haze, never quite clear until you go there (a curiosity gap). One you
## have looked at is sighted and goes on the map as a question mark; once you've walked its ground, by its
## name. Pure.
class_name Silhouettes
extends RefCounted

## Nearer than this (m) a shape is as it is; past FAR it is as dark as it gets (SHADE of the way to the
## silhouette colour).
const NEAR := 70.0
const FAR := 220.0
const SHADE := 0.82
## How far (m) a shape is sighted from, and how near the middle of the view it must be (the cosine of the
## angle off the look direction).
const SIGHT_RANGE := 900.0
const SIGHT_COS := 0.82


## 0 … SHADE: how far into silhouette a shape `distance` metres off is.
static func shade(distance: float) -> float:
	return SHADE * smoothstep(NEAR, FAR, distance)


## Whether a shape at `at` is sighted from `eye` looking along `look`: in range, past NEAR (nearer, you
## are there) and near the middle of the view. Flat on the ground plane.
static func sighted(eye: Vector3, look: Vector3, at: Vector3) -> bool:
	var to := Vector2(at.x - eye.x, at.z - eye.z)
	var d := to.length()
	if d < NEAR or d > SIGHT_RANGE:
		return false
	var flat := Vector2(look.x, look.z)
	if flat.length_squared() < 0.0001:
		return false
	return flat.normalized().dot(to / d) >= SIGHT_COS


## The save's id for a shape of `kind` at x, z.
static func id(kind: String, x: float, z: float) -> String:
	return "%s@%d,%d" % [kind, roundi(x), roundi(z)]


## The map's label for a sighted shape: "?" until its ground has been walked (`visited`), then `name`.
static func label(name: String, visited: bool) -> String:
	return name if visited else "?"
