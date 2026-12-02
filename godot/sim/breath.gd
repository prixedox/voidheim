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
## Before that, terraforming brings back at most FLOOD_HOLD of it, so the finale's flood (X3) has the rest.
static func world_colour(planet: Dictionary) -> float:
	if Terraform.reached(planet, "breathable"):
		return 1.0
	return clampf(Terraform.progress(planet), 0.0, 1.0) * FLOOD_HOLD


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
	var sized: Array[Vector3] = []
	for s: Vector2 in spots:
		sized.append(Vector3(s.x, s.y, SPOT_RADIUS))
	return pack_sized(sized, near)


## 1 inside `r`'s inner part, easing to 0 at `r`.
static func _falloff(d: float, r: float) -> float:
	return 1.0 - smoothstep(r * 0.65, r, d)


## v13 W1, breath you can hear: the suit's breathing tracks the air left as well as effort, a heartbeat
## comes in under it as the air runs out, and stepping back into air after a trip out gives a long exhale.
## Seconds of air at which the fear starts, and at which it is full.
const FEAR_FROM := 60.0
const FEAR_FULL := 5.0
## Outside at least this long (s) before coming back into air counts as a trip, and earns the exhale.
const RELIEF_AFTER := 8.0


## 0 … 1: how frightened the body is by the air left (s; INF when breathing freely).
static func fear(air_seconds: float) -> float:
	if air_seconds == INF:
		return 0.0
	return 1.0 - smoothstep(FEAR_FULL, FEAR_FROM, air_seconds)


## How fast the breathing loop plays (1 as made): effort or fear, whichever is stronger.
static func breath_rate(effort: float, fright: float) -> float:
	return lerpf(0.85, 1.85, maxf(effort, fright * 0.95))


## The breathing loop's loudness, 0 … 1.
static func breath_level(effort: float, fright: float) -> float:
	return lerpf(0.12, 0.6, maxf(effort, fright * 0.85))


## The heartbeat loop's loudness, 0 … 1: silent until the air is well down, then rising.
static func heart_level(fright: float) -> float:
	return smoothstep(0.35, 1.0, fright) * 0.7


## How fast the heartbeat plays (1 = about 60 beats a minute).
static func heart_rate(fright: float) -> float:
	return lerpf(1.0, 2.0, fright)


## Whether coming back into air after `outside_for` seconds outside earns the exhale of relief.
static func relief(outside_for: float) -> bool:
	return outside_for >= RELIEF_AFTER


## v13 W2, the colour bloom: an air spot that comes alive (placed, or its power back) pushes its colour out
## from nothing to SPOT_RADIUS over BLOOM_SECONDS, easing out, with a soft chord.
const BLOOM_SECONDS := 1.6


## The colour's reach (m) round an air spot `age` seconds after it came alive (INF: long alive).
static func bloom_radius(age: float) -> float:
	if age >= BLOOM_SECONDS:
		return SPOT_RADIUS
	var t := clampf(age / BLOOM_SECONDS, 0.0, 1.0)
	return SPOT_RADIUS * (1.0 - (1.0 - t) * (1.0 - t))


## The air spots for the shader with their own reach: `spots` as (x, z, radius), the MAX_SPOTS whose edge is
## nearest `near` first (so a wide one, like the finale's flood, is never left out), padded with zeros.
static func pack_sized(spots: Array[Vector3], near: Vector2) -> Array[Vector4]:
	var sorted := spots.duplicate()
	sorted.sort_custom(func(a: Vector3, b: Vector3) -> bool: return Vector2(a.x, a.y).distance_to(near) - a.z < Vector2(b.x, b.y).distance_to(near) - b.z)
	var out: Array[Vector4] = []
	for s: Vector3 in sorted.slice(0, MAX_SPOTS):
		out.append(Vector4(s.x, s.y, s.z, 0.0))
	while out.size() < MAX_SPOTS:
		out.append(Vector4.ZERO)
	return out


## v13 W3, home feels like home: in the pod's air or a base's rooms with their air up, the view warms,
## the HUD quietens and the wind drops away; stepping out, the world goes grey and the wind comes up.
## Seconds to settle in, and to step back out.
const HOME_IN := 1.5
const HOME_OUT := 0.6
## How far the HUD fades at home (its vitals stay readable), and how much of the wind is shut out.
const HOME_HUD_FADE := 0.55
const HOME_WIND_CUT := 0.85


## The home feeling (0 out … 1 in) moved toward `inside` over `dt` seconds.
static func home_step(home: float, inside: bool, dt: float) -> float:
	if inside:
		return minf(1.0, home + dt / HOME_IN)
	return maxf(0.0, home - dt / HOME_OUT)


## The wind's loudness with `home` of the walls round you.
static func home_wind(wind: float, home: float) -> float:
	return wind * (1.0 - HOME_WIND_CUT * home)


## v13 W4, the edge is a decision: stepping out past the mint line chimes in the helmet and pulses the
## spare-metres readout once, so going out is a choice you notice.
## How long the readout pulses (s).
const EDGE_PULSE := 0.9


## Whether `at` (x, z) is within any air spot's colour reach (`spots` as x, z, reach).
static func inside_air(at: Vector2, spots: Array[Vector3]) -> bool:
	for s: Vector3 in spots:
		if at.distance_to(Vector2(s.x, s.y)) < s.z:
			return true
	return false


## v13 X1, your colour on the map: the map is drawn grey like the world, colour round your air spots and
## everywhere as far as terraforming has gone, and says how much of the world is in colour.
## The least a spot's colour is drawn across on the map (px of 640), so a lone relay still shows.
const MAP_SPOT_MIN_PX := 12.0


## 0 … 1: how much of a world of `radius` metres is in colour: terraforming's share, and the air spots'
## reach (x, z, reach) over the rest; overlaps are counted twice, so it is a little generous.
static func colour_share(spots: Array[Vector3], world: float, radius: float) -> float:
	var covered := 0.0
	for s: Vector3 in spots:
		covered += s.z * s.z
	covered = minf(1.0, covered / (radius * radius))
	return clampf(world + (1.0 - world) * covered, 0.0, 1.0)


## The share as the map writes it: "12 % IN COLOUR", with hundredths under one per cent (early on, a pod
## and a few relays are a few hundredths of the world).
static func share_text(share: float) -> String:
	return pct_text(share) + " IN COLOUR"


## A share as a percentage: "12 %", with hundredths under one per cent.
static func pct_text(share: float) -> String:
	var pct := share * 100.0
	return ("%.2f" % pct if pct < 1.0 and pct > 0.0 else "%d" % roundi(pct)) + " %"


## v13 X3, the finale floods with colour: when a world becomes breathable its colour doesn't switch on, it
## runs out from the pod to the horizon over FLOOD_SECONDS (easing in and out, the air's mint line riding the
## front), and only then is the whole world in colour (peak-end: the last memory is the strongest).
const FLOOD_SECONDS := 10.0
## Past the far fog, so the front leaves the screen before the world goes over to full colour.
const FLOOD_REACH := 1200.0
## The most of the world's colour terraforming brings back before the air is breathable.
const FLOOD_HOLD := 0.6


## The flood's reach (m) from the pod `age` seconds after the world became breathable (0 before it began).
static func flood_radius(age: float) -> float:
	if age <= 0.0:
		return 0.0
	return FLOOD_REACH * smoothstep(0.0, 1.0, age / FLOOD_SECONDS)


## Whether going from stage `before` to `after` (Terraform.STAGES indices) turns the air breathable, so the
## flood begins, even when a jump skips past the stage.
static func floods_at(before: int, after: int) -> bool:
	var at := -1
	for i in Terraform.STAGES.size():
		if Terraform.STAGES[i][0] == "breathable":
			at = i
	return before < at and after >= at


## Whether a flood `age` seconds old is still running (negative: none).
static func flooding(age: float) -> bool:
	return age >= 0.0 and age < FLOOD_SECONDS


## The whole world's colour with a flood `age` seconds old: until it has run, what terraforming had before
## the air turned breathable; then all of it.
static func flood_world(planet: Dictionary, age: float) -> float:
	if flooding(age):
		return clampf(Terraform.progress(planet), 0.0, 1.0) * FLOOD_HOLD
	return world_colour(planet)


## v13 Z5, fair loss: the pack you dropped where you fell keeps a little colour round it in the grey (not
## air: only drawn), so the way back to it shows from afar; taking it back is its own small victory.
const PACK_RADIUS := 6.0


## Your dropped packs (x, z) as colour spots for the shader.
static func pack_spots(packs: Array[Vector2]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p: Vector2 in packs:
		out.append(Vector3(p.x, p.y, PACK_RADIUS))
	return out


## v13 Y2, the key image: the colour's reach round the relay the pilot stands by on the title (m), small, so
## the circle and its mint line sit in frame and the rest of the world is grey.
const KEY_ART_AIR := 7.0
