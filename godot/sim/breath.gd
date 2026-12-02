## Colour is air (docs/art-direction.md): the dead planet is drawn drained of colour, and colour lives only
## where there is air: round the pod, oxygen generators and relays, and in a small bubble round your own
## helmet that shrinks as your suit runs out. Terraforming gives the whole world its colour back. The
## strong accent inks (oxygen mint, signal orange, lava, glowing ore) keep their colour everywhere, so what
## matters stands out of the grey. BreathFx draws it; this is its arithmetic, shared with the tests.
class_name Breath
extends RefCounted

## How far colour reaches round an air spot (m): past the relay's own reach, fading over the last part.
const SPOT_RADIUS := 16.0
## The colour bubble round a full suit (m); it shrinks with the air left, down to SUIT_EMPTY.
const SUIT_RADIUS := 4.0
const SUIT_EMPTY := 0.6
## How much colour the dead world keeps (0 grey … 1 full).
const DEAD_COLOUR := 0.12
## The most air spots the shader takes; more are dropped, farthest first.
const MAX_SPOTS := 24


## 0 … 1: how much colour the whole world has from terraforming; all of it once the air is breathable.
static func world_colour(planet: Dictionary) -> float:
	if Terraform.reached(planet, "breathable"):
		return 1.0
	return clampf(Terraform.progress(planet), 0.0, 1.0)


## The colour bubble's radius round the pilot (m) at `air_share` (0 … 1) of a full suit.
static func suit_radius(air_share: float) -> float:
	return lerpf(SUIT_EMPTY, SUIT_RADIUS, clampf(air_share, 0.0, 1.0))


## 0 … 1: how much colour a point on the ground `at` has (the shader's sum, for tests and checks).
static func colour_at(at: Vector2, spots: Array[Vector2], suit_at: Vector2, suit_r: float, world: float) -> float:
	var c := maxf(world, _falloff(at.distance_to(suit_at), suit_r))
	for s: Vector2 in spots:
		c = maxf(c, _falloff(at.distance_to(s), SPOT_RADIUS))
	return lerpf(DEAD_COLOUR, 1.0, c)


## The air spots for the shader: the MAX_SPOTS nearest `near`, each (x, z, radius, 0), padded with zeros.
static func pack(spots: Array[Vector2], near: Vector2) -> Array[Vector4]:
	var sorted := spots.duplicate()
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(near) < b.distance_squared_to(near))
	var out: Array[Vector4] = []
	for s: Vector2 in sorted.slice(0, MAX_SPOTS):
		out.append(Vector4(s.x, s.y, SPOT_RADIUS, 0.0))
	while out.size() < MAX_SPOTS:
		out.append(Vector4.ZERO)
	return out


## 1 inside `r`'s inner part, easing to 0 at `r`.
static func _falloff(d: float, r: float) -> float:
	return 1.0 - smoothstep(r * 0.65, r, d)
