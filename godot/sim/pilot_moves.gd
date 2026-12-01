## The pilot's hand gestures the engine has no clip for: setting a piece down when building, welding a
## ship's plate with both hands, and stooping to pick something up. Each is a few hand targets in time;
## PilotRig bends the arms to them (BodyMesh.pose_arm) over the engine's own pose. Targets are measured
## from the shoulder in arm lengths, in the body's frame: x out to that arm's side, y up, z ahead. Pure:
## every copy in co-op shows the same gesture from the same clock.
class_name PilotMoves
extends RefCounted

## name -> {seconds, keys: [[t share, right hand {x,y,z}, left hand {x,y,z} or null]], dip (m the hips
## sink at the peak), bend (rad the body pitches forward at the peak), buzz (arm lengths of fast jitter:
## the welder's shake)}.
const GESTURES := {
	# Reach out and down, set it, draw the hand back.
	"build": {"seconds": 0.8, "dip": 0.08, "bend": 0.12, "buzz": 0.0, "keys": [
		[0.0, Vector3(0.15, -0.85, 0.2), null],
		[0.35, Vector3(0.0, -0.3, 0.9), Vector3(0.1, -0.6, 0.45)],
		[0.6, Vector3(0.0, -0.45, 0.85), Vector3(0.1, -0.6, 0.45)],
		[1.0, Vector3(0.15, -0.85, 0.2), null],
	]},
	# Both hands on the torch, held out at chest height, shaking a little.
	"weld": {"seconds": 1.0, "dip": 0.04, "bend": 0.08, "buzz": 0.018, "keys": [
		[0.0, Vector3(0.1, -0.7, 0.35), Vector3(0.1, -0.7, 0.35)],
		[0.25, Vector3(-0.2, -0.15, 0.85), Vector3(-0.15, -0.2, 0.8)],
		[0.8, Vector3(-0.2, -0.12, 0.88), Vector3(-0.15, -0.18, 0.82)],
		[1.0, Vector3(0.1, -0.7, 0.35), Vector3(0.1, -0.7, 0.35)],
	]},
	# Stoop, reach to the ground ahead, come back up with it held to the chest.
	"pickup": {"seconds": 1.0, "dip": 0.35, "bend": 0.5, "buzz": 0.0, "keys": [
		[0.0, Vector3(0.15, -0.85, 0.2), null],
		[0.4, Vector3(0.0, -0.95, 0.4), Vector3(0.05, -0.9, 0.35)],
		[0.65, Vector3(-0.1, -0.5, 0.45), Vector3(-0.05, -0.55, 0.4)],
		[1.0, Vector3(0.15, -0.85, 0.2), null],
	]},
}


static func has(name: String) -> bool:
	return GESTURES.has(name)


static func seconds(name: String) -> float:
	return float(GESTURES[name].seconds)


## How much gesture `name` holds the body at `t` seconds in: eased in over its first fifth, out over its
## last quarter; 0 outside it.
static func weight(name: String, t: float) -> float:
	var s := seconds(name)
	if t <= 0.0 or t >= s:
		return 0.0
	var u := t / s
	return smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.75, 1.0, u))


## The hand target of `side` (1 right, -1 left) at `t` seconds into `name`, or null when that hand is
## left to the engine then. Eased between keys; the welder's hands buzz.
static func hand(name: String, side: int, t: float) -> Variant:
	var g: Dictionary = GESTURES[name]
	var keys: Array = g.keys
	var u := clampf(t / seconds(name), 0.0, 1.0)
	var col := 1 if side > 0 else 2
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if u > float(b[0]) and i < keys.size() - 2:
			continue
		var pa: Variant = a[col]
		var pb: Variant = b[col]
		if pa == null and pb == null:
			return null
		var from: Vector3 = pa if pa != null else (pb as Vector3)
		var to: Vector3 = pb if pb != null else (pa as Vector3)
		var k := smoothstep(float(a[0]), float(b[0]), u)
		var at := from.lerp(to, k)
		var buzz := float(g.buzz)
		if buzz > 0.0:
			at += Vector3(sin(t * 47.0) * buzz, sin(t * 61.0 + 1.3) * buzz, 0.0)
		return at
	return null


## How far the hips sink (m) and the body pitches forward (rad) at `t` into `name`.
static func stoop(name: String, t: float) -> Vector2:
	var w := weight(name, t)
	return Vector2(float(GESTURES[name].dip) * w, float(GESTURES[name].bend) * w)
