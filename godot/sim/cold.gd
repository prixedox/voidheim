## The suit's thermal reserve, under each body's own rule. On the dead moon (Outhold) night drains it and
## warming the planet ends that by about the Ice Thaw, so terraforming is survival, not only a score. On
## Rime nights bite harder, days are cold too, and the sun gives nothing back. On Cinder the sun cooks the
## suit by day and heaters are no help; you work at night, or from shelter to shelter. Shelter (the pod, a
## sealed room, a ship's cabin) always restores it, and a heater close by does where cold is the danger.
## Empty, it takes your health. A better suit insulates. Pure.
class_name Cold
extends RefCounted

const MAX := 100.0
## Reserve lost per second at the rule's worst on an unwarmed planet with no insulation.
const CHILL := 0.8
## Reserve gained per second sheltered or by a heater, and from the passive easing (sun or night) at full.
const WARM := 12.0
const EASE := 0.6
## Health lost per second with the reserve empty.
const DPS := 2.0
## Planet Heat at which a thawing body's cold stops (about the Ice Thaw).
const ENDS_AT_HEAT := 3000.0
## A heater warms you this close (m).
const HEATER_REACH := 7.0
## body -> {night, day: how hard each drains (× CHILL), eases ("day", "night" or "": when the reserve
## refills by itself), heaters (whether a heater helps), thaws (whether planet Heat weakens it), gauge
## (the HUD's name for the reserve), danger (what the HUD warns of), shades (whether sunshades cool it),
## brief (what the system map says of it before you fly there, v14 PT15)}
const BODY := {
	"outhold": {"night": 1.0, "day": 0.0, "eases": "day", "heaters": true, "thaws": true, "gauge": "HEAT", "brief": "the night drains HEAT", "danger": "The night is draining the suit's heat (HEAT). Stand by a heater or get indoors before it runs out."},
	"rime": {"night": 1.5, "day": 0.35, "eases": "", "heaters": true, "thaws": true, "gauge": "HEAT", "brief": "the cold drains HEAT day and night, worst in the long nights", "danger": "Rime's cold never lets up: even by day the suit loses heat (HEAT). Go from heater to heater."},
	"verdance": {"night": 0.9, "day": 0.9, "eases": "", "heaters": false, "thaws": false, "gauge": "FILTER", "brief": "spores clog the FILTER day and night", "danger": "Verdance's spores are clogging the suit's filter (FILTER). Get under a roof or into the ship before it chokes."},
	"shard_belt": {"night": 1.4, "day": 0.5, "eases": "", "heaters": true, "thaws": false, "gauge": "HEAT", "brief": "the dark drains HEAT day and night", "danger": "Out in the belt the dark takes the suit's heat day and night (HEAT). Keep a heater close, or the ship."},
	"cinder": {"night": 0.0, "day": 1.3, "eases": "night", "heaters": false, "thaws": false, "shades": true, "gauge": "COOL", "brief": "the sun drains COOL by day; the nights are safe", "danger": "Cinder's sun is cooking the suit (COOL). Work at night, or get under a roof before it runs out."},
}


## Reserve lost per second outside on `body`: `daylight` 0 (night) … 1, `heat` the planet's Heat value,
## `insulation` 0 … 1 the share the suit keeps out (see Gear.insulation).
## `crust` 0 … 1 how far sunshades have cooled Cinder (Terraform.crust).
static func chill(daylight: float, heat: float, body: String, insulation: float, crust: float = 0.0) -> float:
	var rule: Dictionary = BODY[body]
	var raw := CHILL * (float(rule.night) * (1.0 - daylight) + float(rule.day) * daylight)
	var thaw := 1.0 - smoothstep(0.0, ENDS_AT_HEAT, heat) if rule.thaws else 1.0
	var shaded := 1.0 - crust if rule.get("shades", false) else 1.0
	return raw * thaw * shaded * (1.0 - insulation)


## What the reserve regains per second by itself on `body` at `daylight`.
static func easing(daylight: float, body: String) -> float:
	match BODY[body].eases:
		"day":
			return EASE * daylight
		"night":
			return EASE * (1.0 - daylight)
	return 0.0


## Whether a heater close by restores the reserve on `body`.
static func heaters_help(body: String) -> bool:
	return BODY[body].heaters


## The reserve `dt` seconds on: restored fast when `warm`, else eased by `ease` and drained by `chill_rate`.
static func step(reserve: float, dt: float, chill_rate: float, warm: bool, ease: float) -> float:
	var gain := WARM if warm else ease - chill_rate
	return clampf(reserve + gain * dt, 0.0, MAX)


## Health lost per second at this reserve.
static func dps(reserve: float) -> float:
	return DPS if reserve <= 0.0 else 0.0


## Seconds until the reserve runs out at this rate; INF when it doesn't fall.
static func seconds_left(reserve: float, chill_rate: float, warm: bool, ease: float) -> float:
	var loss := 0.0 if warm else chill_rate - ease
	return INF if loss <= 0.0 else reserve / loss


## What the system map says of `body`'s suit danger before you fly there (v14 PT15): what drains which
## gauge and when, what slows it (the first module for that gauge, a Cold Ward) and what refills it.
## PT15 found the map silent on Cinder's sun and the Belt's cold. "" for a body with no such rule.
static func warning(body: String) -> String:
	if not BODY.has(body):
		return ""
	var rule: Dictionary = BODY[body]
	var module := ""
	for id: String in Modules.DEFS:
		if module == "" and (Modules.DEFS[id].get("gauges", []) as Array).has(rule.gauge):
			module = Items.display_name(id)
	return "Suit: %s. A %s or a %s slows it; a roof%s refills it." % [rule.brief, module, Items.display_name("cold_ward"), " or a heater" if rule.heaters else ""]
