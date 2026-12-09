## Accessibility (v12 T3): captions for the sounds that warn, a colour-blind safe palette for the HUD's
## bars, and hold-or-toggle for held actions. The settings themselves live in VoidSettings. Pure.
class_name Access
extends RefCounted

## One-shot sounds worth a caption: name (or a prefix ending in "_") -> the caption shown.
const CAPTIONS := {
	"windup_": "[creature winds up]",
	"windup_boss": "[guardian winds up]",
	"boss_roar": "[guardian roars]",
	"rumble": "[the ground rumbles]",
	"alarm": "[suit alarm]",
	"alarm_air": "[suit alarm: air low]",
	"alarm_breach": "[suit alarm: breach]",
	"alarm_cold": "[suit alarm: cold]",
	"meteor_fall": "[meteor falling]",
	"glob_spit": "[something spits]",
	"dig": "[something burrows]",
	"hurt": "[you are hurt]",
	"thunder": "[thunder]",
	"exhale": "[you breathe out: back in air]",
	"bloom": "[air flows out: colour returns]",
	"flood": "[the air rushes out to the horizon]",
	"edge": "[helmet chime: leaving the air]",
}
## Loops captioned when they swell past LOOP_ON (and again only after falling under LOOP_OFF).
const LOOP_CAPTIONS := {
	"storm": "[storm howls]",
	"war_drums": "[war drums]",
	"thruster": "",
	"heartbeat": "[your heart pounds]",
}
const LOOP_ON := 0.35
const LOOP_OFF := 0.1
## Seconds a caption stays on screen.
const CAPTION_SECONDS := 3.0

## HUD bar colours per palette. "safe" avoids red/green pairs (Okabe-Ito hues) and is told apart by
## lightness too.
const PALETTES := {
	"normal": {"health": Color(0.9, 0.3, 0.28), "stamina": Color(0.95, 0.75, 0.25), "oxygen": Color(0.35, 0.8, 1.0),
		"heat": Color(1.0, 0.55, 0.3), "warn": Color(1.0, 0.4, 0.3), "good": Color(0.45, 0.9, 0.5)},
	"safe": {"health": Color(0.84, 0.37, 0.0), "stamina": Color(0.94, 0.89, 0.26), "oxygen": Color(0.34, 0.71, 0.91),
		"heat": Color(0.8, 0.47, 0.65), "warn": Color(0.84, 0.37, 0.0), "good": Color(0.0, 0.45, 0.7)},
}
## Actions that may be held or toggled.
const TOGGLES := ["sprint", "block"]


## The caption for one-shot `name`, "" when it has none (an exact entry wins over a prefix).
static func caption(name: String) -> String:
	if CAPTIONS.has(name) and not name.ends_with("_"):
		return CAPTIONS[name]
	for key: String in CAPTIONS:
		if key.ends_with("_") and name.begins_with(key):
			return CAPTIONS[key]
	return ""


## Whether loop `name` at `level` should caption now, given whether it was `on` before. Returns the new
## {on, show} pair: show is true on the rising edge only.
static func loop_edge(name: String, level: float, on: bool) -> Dictionary:
	if not LOOP_CAPTIONS.has(name) or String(LOOP_CAPTIONS[name]) == "":
		return {"on": false, "show": false}
	if not on and level >= LOOP_ON:
		return {"on": true, "show": true}
	if on and level < LOOP_OFF:
		return {"on": false, "show": false}
	return {"on": on, "show": false}


## The colour of `what` (a bar name, "warn" or "good") in palette `name` (unknown names fall back to normal).
static func color(name: String, what: String) -> Color:
	var p: Dictionary = PALETTES.get(name, PALETTES.normal)
	return p.get(what, PALETTES.normal.get(what, Color.WHITE))


## A held action's state after a press or release: held mode follows the button; toggle mode flips on
## each press and ignores releases.
static func held(toggle: bool, was: bool, pressed: bool) -> bool:
	if not toggle:
		return pressed
	return not was if pressed else was
