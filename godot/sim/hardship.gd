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


# --- v12 T7: new-game tuning. A world also carries a tuning: numbers that scale how hard the land
# itself is, on top of its death mode. Presets fill it in; Custom lets each number be set. An empty
# tuning (every save from before T7) is Standard: every scale 1, the mode's own drops, no creative.

## key -> {name, min, max, step}: the scales a tuning holds (1 is Standard).
const SCALES := {
	"air": {"name": "Air use", "min": 0.5, "max": 2.0, "step": 0.1},
	"damage": {"name": "Damage taken", "min": 0.25, "max": 2.0, "step": 0.05},
	"costs": {"name": "Recipe and build costs", "min": 0.5, "max": 2.0, "step": 0.05},
	"milestones": {"name": "Milestone and Beacon costs", "min": 0.5, "max": 2.0, "step": 0.05},
	"density": {"name": "Creatures", "min": 0.25, "max": 2.0, "step": 0.05},
}
const SCALE_ORDER: Array[String] = ["air", "damage", "costs", "milestones", "density"]
## preset id -> {name, about, mode (a MODES id), tuning}. "custom" starts from Standard's numbers.
const PRESETS := {
	"relaxed": {"name": "Relaxed", "about": "Air lasts longer, things cost less, fewer creatures; falling costs nothing.", "mode": "pioneer",
		"tuning": {"air": 0.7, "costs": 0.75, "milestones": 0.75, "density": 0.6}},
	"standard": {"name": "Standard", "about": "The world as it was made to be played.", "mode": "frontier", "tuning": {}},
	"hard": {"name": "Hard", "about": "Air runs out faster, everything costs more, more creatures; the planet keeps a second pack.", "mode": "ironman",
		"tuning": {"air": 1.3, "costs": 1.25, "milestones": 1.25, "density": 1.4}},
	"custom": {"name": "Custom", "about": "Set each number yourself.", "mode": "frontier", "tuning": {}},
	"creative": {"name": "Creative", "about": "Build freely: nothing costs, nothing hurts, and the jet flies.", "mode": "pioneer",
		"tuning": {"creative": true}},
}
const PRESET_ORDER: Array[String] = ["relaxed", "standard", "hard", "custom", "creative"]
const DEFAULT_PRESET := "standard"


## A world's tuning with every key filled in: the scales (1 when missing), `drops` (the death mode's own
## unless the tuning says) and `creative` (false when missing; it zeroes damage and costs).
## v14 Y4: which way Creative flight goes for the controls held: 1 up (jump), -1 down (sink, or jump with
## sprint as before), 0 neither (aloft, you hang). Sinking needs no jump held, so a pad's B alone takes
## you down.
static func creative_lift(jump: bool, sprint: bool, sink: bool) -> int:
	if sink or (jump and sprint):
		return -1
	return 1 if jump else 0


static func tune(mode: String, tuning: Dictionary) -> Dictionary:
	var out := {}
	for key: String in SCALES:
		out[key] = float(tuning.get(key, 1.0))
	out.drops = bool(tuning.get("drops", MODES[mode].drops))
	out.creative = bool(tuning.get("creative", false))
	if out.creative:
		out.damage = 0.0
		out.costs = 0.0
		out.drops = false
		out.air = 0.0
	return out


## How hard blows land in a world: the death mode's scale times the tuning's.
static func damage(mode: String, tuning: Dictionary) -> float:
	return float(MODES[mode].damage) * float(tune(mode, tuning).damage)


## `cost` ({item: n}) scaled by `mult`: each count rounded up, never below 1, and empty (free) at 0.
static func scale_cost(cost: Dictionary, mult: float) -> Dictionary:
	if is_equal_approx(mult, 1.0):
		return cost
	var out := {}
	if mult <= 0.0:
		return out
	for id: String in cost:
		out[id] = maxi(1, ceili(int(cost[id]) * mult))
	return out


## A ladder of {cost, …} (Milestones.TIERS or Beacon.PHASES) with every cost scaled by `mult` (the
## tuning's `milestones`); the ladder itself at 1.
static func ladder(tiers: Array, mult: float) -> Array:
	if is_equal_approx(mult, 1.0):
		return tiers
	var out := []
	for t: Dictionary in tiers:
		var copy := t.duplicate()
		copy.cost = scale_cost(t.cost, mult)
		out.append(copy)
	return out


## Whether `v` is a well-formed tuning from a save: known keys only, scales within their range.
static func valid_tuning(v: Variant) -> bool:
	if typeof(v) != TYPE_DICTIONARY:
		return false
	for key: Variant in v:
		if SCALES.has(key):
			var x: Variant = v[key]
			if typeof(x) not in [TYPE_INT, TYPE_FLOAT] or float(x) < float(SCALES[key].min) - 0.001 or float(x) > float(SCALES[key].max) + 0.001:
				return false
		elif key in ["drops", "creative"]:
			if typeof(v[key]) != TYPE_BOOL:
				return false
		else:
			return false
	return true


## The preset a world's mode and tuning match ("custom" when none does).
static func preset_of(mode: String, tuning: Dictionary) -> String:
	for id: String in PRESET_ORDER:
		if id == "custom":
			continue
		if PRESETS[id].mode == mode and tune(mode, PRESETS[id].tuning) == tune(mode, tuning):
			return id
	return "custom"


## One line naming a world's settings, for the load list and the pause menu: its preset, or Custom with
## the death mode and the numbers that differ.
static func describe(mode: String, tuning: Dictionary) -> String:
	var id := preset_of(mode, tuning)
	if id != "custom":
		return PRESETS[id].name
	var t := tune(mode, tuning)
	var parts := PackedStringArray([MODES[mode].name])
	for key: String in SCALE_ORDER:
		if not is_equal_approx(float(t[key]), 1.0):
			parts.append("%s ×%.2f" % [SCALES[key].name, float(t[key])])
	if t.drops != bool(MODES[mode].drops):
		parts.append("pack drops" if t.drops else "pack kept")
	return "Custom: %s" % ", ".join(parts)


## A world seed from what was typed on the New World page: a whole number 1–1999999999 is used as it
## is; anything else (words) is hashed into that range, so the same words make the same land.
static func seed_from(typed: String) -> int:
	var s := typed.strip_edges()
	if s.is_valid_int() and int(s) >= 1 and int(s) <= 1999999999:
		return int(s)
	return 1 + (absi(hash(s)) % 1999999999)


## A fresh random seed for a new world.
static func random_seed() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi_range(1, 1999999999)
