## How harsh a world is, chosen when it starts, and Trauma: waking from a fall weakened for a while, more
## so if you fall again before it passes. Mistakes cost time and resources, never what you built. Pure.
class_name Hardship
extends RefCounted

## mode -> {name, about, damage (scale on blows you take), drops (your pack stays where you fell),
## trauma (you wake weakened), takes_old_pack (falling again while a pack lies out loses that pack)}
const MODES := {
	"pioneer": {"name": "Pioneer", "about": "Blows hurt half as much, and falling costs nothing but the walk back.", "damage": 0.5, "drops": false, "trauma": false, "takes_old_pack": false},
	"frontier": {"name": "Frontier", "about": "Falling leaves your pack where you fell, and you wake weakened for a while.", "damage": 1.0, "drops": true, "trauma": true, "takes_old_pack": false},
	"ironman": {"name": "Ironman", "about": "Blows hurt harder, and fall again before you recover your pack and the planet keeps it.", "damage": 1.25, "drops": true, "trauma": true, "takes_old_pack": true},
}
const DEFAULT := "frontier"
const ORDER: Array[String] = ["pioneer", "frontier", "ironman"]

## Trauma lasts this long after waking (seconds); each stack takes this share off max health and
## stamina, up to TRAUMA_MAX stacks.
const TRAUMA_SECONDS := 300.0
const TRAUMA_PER_STACK := 0.15
const TRAUMA_MAX := 3


static func none() -> Dictionary:
	return {"stacks": 0, "left": 0.0}


## Trauma after waking from a fall in `mode`: one more stack (up to the limit), the clock restarted.
static func after_death(trauma: Dictionary, mode: String) -> Dictionary:
	if not MODES[mode].trauma:
		return none()
	return {"stacks": mini(int(trauma.stacks) + 1, TRAUMA_MAX), "left": TRAUMA_SECONDS}


## Trauma `dt` seconds on: it wears off all at once when its clock runs out.
static func step(trauma: Dictionary, dt: float) -> Dictionary:
	var left := float(trauma.left) - dt
	if left <= 0.0:
		return none()
	return {"stacks": int(trauma.stacks), "left": left}


## What Trauma leaves of max health and stamina (1 with none).
static func max_scale(trauma: Dictionary) -> float:
	return 1.0 - TRAUMA_PER_STACK * int(trauma.stacks)


## Whether `v` is a well-formed Trauma from a save.
static func valid_trauma(v: Variant) -> bool:
	if typeof(v) != TYPE_DICTIONARY or not (v as Dictionary).has("stacks") or not (v as Dictionary).has("left"):
		return false
	var stacks: Variant = v.stacks
	var left: Variant = v.left
	return typeof(stacks) in [TYPE_INT, TYPE_FLOAT] and float(stacks) == floorf(float(stacks)) and float(stacks) >= 0.0 and float(stacks) <= TRAUMA_MAX \
		and typeof(left) in [TYPE_INT, TYPE_FLOAT] and float(left) >= 0.0 and float(left) <= TRAUMA_SECONDS
