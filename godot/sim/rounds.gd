## Simulated gameplay rounds (checks/rounds.gd): a bot plays the real game round after round (mines, crafts
## and builds, eats, walks out past its air and back, fights, saves and loads) and after every step the
## world must still make sense. This holds what "makes sense" means, so the bot only plays.
class_name Rounds
extends RefCounted

## What a round does, in order: "lost" walks out until the air runs out, falls and takes the pack back.
const STEPS := ["mine", "build", "eat", "trek", "fight", "lost", "save"]
## How many rounds a run plays unless told otherwise (--rounds=N).
const DEFAULT_ROUNDS := 2
## How far out a trek walks (m): past the pod's air, not past the suit's.
const TREK := 120.0
## Below the ground by more than this (m) is fallen through it.
const UNDER_GROUND := 3.0


## What's wrong with a snapshot of the pilot ({position, ground, health, max_health, oxygen, max_oxygen,
## stamina, max_stamina, heat, inventory}); empty when it all holds.
static func problems(s: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var p: Vector3 = s.position
	if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)):
		out.append("position isn't finite: %s" % p)
	elif p.y < float(s.ground) - UNDER_GROUND:
		out.append("fell through the ground: y %.1f, ground %.1f" % [p.y, s.ground])
	for v: String in ["health", "oxygen", "stamina"]:
		var x := float(s[v])
		var most := float(s["max_" + v])
		if not is_finite(x) or x < -0.001 or x > most + 0.001:
			out.append("%s %.2f outside 0 … %.2f" % [v, x, most])
	if not is_finite(float(s.heat)):
		out.append("heat isn't finite")
	var inv: Dictionary = s.inventory
	for id: String in inv:
		if typeof(inv[id]) != TYPE_INT or int(inv[id]) <= 0:
			out.append("inventory holds %s × %s" % [inv[id], id])
		elif not Items.DEFS.has(id):
			out.append("inventory holds an unknown item %s" % id)
	return out


## Where differences lie between two saves' dictionaries ("" when they match): the save written, read back.
static func save_drift(a: Dictionary, b: Dictionary, path := "") -> String:
	for k: Variant in a:
		var here := "%s.%s" % [path, k]
		if not b.has(k):
			return "%s missing after reload" % here
		var x: Variant = a[k]
		var y: Variant = b[k]
		if x is Dictionary and y is Dictionary:
			var d := save_drift(x, y, here)
			if d != "":
				return d
		elif (x is float or x is int) and (y is float or y is int):
			if absf(float(x) - float(y)) > 0.001:
				return "%s was %s, reloads as %s" % [here, x, y]
		elif str(x) != str(y):
			return "%s was %s, reloads as %s" % [here, str(x).left(80), str(y).left(80)]
	return ""
