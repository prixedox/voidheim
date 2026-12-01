## Zero-g on a void world (the Shard Belt): off a shard and over the open void the pilot floats, keeping
## the way they were going under a faint pull toward the shattered core. The suit's sticks nudge, the Jump
## Jet thrusts where you look for as long as you hold it, and jumping against rock pushes off it. Pure.
class_name ZeroG
extends RefCounted

## The share of the world's gravity left over the open void: enough that a drifter sinks toward the dark
## in half a minute or so, not so much that it reads as a fall.
const DRIFT_PULL := 0.06
## The suit's own nudge from the sticks (m/s² along the wish), and the drift speed it won't push past.
const NUDGE := 1.2
const NUDGE_TOP := 4.0
## The Jump Jet held in zero-g: its push (m/s² along the view), stamina a second, and the top speed.
const JET_THRUST := 9.0
const JET_DRAIN := 12.0
const JET_TOP := 14.0
## Speed off a push against rock (m/s), and the stamina it costs.
const PUSH_SPEED := 6.5
const PUSH_STAMINA := 8.0


## Floating: on a void world, off the ground, with only the void below.
static func floating(void_world: bool, on_floor: bool, over_void: bool) -> bool:
	return void_world and not on_floor and over_void


## Downward pull (m/s²) for a body of `gravity` (m/s²): the faint drift when floating, all of it otherwise.
static func pull(gravity: float, floats: bool) -> float:
	return gravity * DRIFT_PULL if floats else gravity


## The velocity after `dt` s of the sticks' `wish` (world, length 0 … 1): a gentle push that never takes
## the speed along the wish past NUDGE_TOP, and never brakes a faster drift.
static func nudge(vel: Vector3, wish: Vector3, dt: float) -> Vector3:
	if wish.length() < 0.01:
		return vel
	var along := vel.dot(wish.normalized())
	if along >= NUDGE_TOP:
		return vel
	return vel + wish * minf(NUDGE * dt, NUDGE_TOP - along)


## The velocity after `dt` s of jet thrust along `look` (world, any length): it adds up to JET_TOP along
## the look, and steering it turns a drift.
static func thrust(vel: Vector3, look: Vector3, dt: float) -> Vector3:
	var dir := look.normalized()
	var along := vel.dot(dir)
	if along >= JET_TOP:
		return vel
	return vel + dir * minf(JET_THRUST * dt, JET_TOP - along)


## The velocity leaving rock whose face points along `normal`, looking along `look`: off the face the way
## you look, or straight out if you look into the rock. Always PUSH_SPEED, always away from the face.
static func push_off(normal: Vector3, look: Vector3) -> Vector3:
	var n := normal.normalized()
	var dir := look.normalized()
	if dir.dot(n) < 0.2:
		# Looking into the face or along it: what of the look runs along the face, plus a firm push out.
		dir = (dir - n * dir.dot(n)) * 0.5 + n
	return dir.normalized() * PUSH_SPEED


## A ship's own zero-g: flying (or adrift) over the open void of a void world it feels only the faint
## drift pull, so its dampeners hold it with a whisper of thrust and it keeps any heading, not levelled to
## a horizon. Over a shard, or on any other world, it has the world's full gravity.
static func ship_floats(void_world: bool, over_void: bool) -> bool:
	return void_world and over_void


## The gravity (m/s²) a ship of world gravity `gravity` feels.
static func ship_gravity(gravity: float, void_world: bool, over_void: bool) -> float:
	return pull(gravity, ship_floats(void_world, over_void))


## Mining by hand afloat: with nothing to brace against, a drill blow lands at MINE_SHARE of its force and
## its kick pushes the miner back off the node at RECOIL m/s, so a floater mines in short drifts back in.
const MINE_SHARE := 0.6
const RECOIL := 2.5


## The share of a drill blow's force that lands: all of it standing, MINE_SHARE afloat.
static func mine_share(floats: bool) -> float:
	return MINE_SHARE if floats else 1.0


## The miner's velocity after a blow at `at` from `from`, floating: `vel` plus RECOIL away from the node.
static func recoil(vel: Vector3, from: Vector3, at: Vector3) -> Vector3:
	var away := from - at
	if away.length() < 0.01:
		return vel
	return vel + away.normalized() * RECOIL
