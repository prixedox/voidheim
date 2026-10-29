## Health, stamina and oxygen, ported from v7's vitals.ts. Pure: step() returns new values.
class_name Vitals
extends RefCounted

const O2_DRAIN := 0.9
const O2_SPRINT_MULT := 1.8
const O2_REFILL := 25.0
const SUFFOCATION_DPS := 5.0
const SHELTER_REGEN := 3.0
const STAMINA_SPRINT_DRAIN := 14.0
const STAMINA_REGEN := 18.0
const ENCUMBERED_DRAIN := 6.0

var health := 100.0
var max_health := 100.0
var stamina := 100.0
var max_stamina := 100.0
var oxygen := 100.0
var max_oxygen := 100.0


func copy() -> Vitals:
	var v := Vitals.new()
	v.health = health
	v.max_health = max_health
	v.stamina = stamina
	v.max_stamina = max_stamina
	v.oxygen = oxygen
	v.max_oxygen = max_oxygen
	return v


## One step: oxygen drains outside breathable air (faster sprinting) and refills inside it; with none
## left you suffocate; health regenerates while breathing well; sprinting and carrying too much drain
## stamina, which otherwise recovers.
## `input` keys: dt, breathable, sprinting, encumbered, dps (damage per second), health_regen.
func step(input: Dictionary) -> Vitals:
	var dt: float = input.dt
	var breathable: bool = input.get("breathable", false)
	var sprinting: bool = input.get("sprinting", false)
	var v := copy()
	if breathable:
		v.oxygen = minf(max_oxygen, oxygen + O2_REFILL * dt)
	else:
		v.oxygen = maxf(0.0, oxygen - O2_DRAIN * (O2_SPRINT_MULT if sprinting else 1.0) * dt)
	var h := health - float(input.get("dps", 0.0)) * dt
	if v.oxygen <= 0.0:
		h -= SUFFOCATION_DPS * dt
	else:
		h += (float(input.get("health_regen", 0.0)) + (SHELTER_REGEN if breathable else 0.0)) * dt
	v.health = clampf(h, 0.0, max_health)
	var s: float
	if sprinting:
		s = stamina - STAMINA_SPRINT_DRAIN * dt
	elif input.get("encumbered", false):
		s = stamina - ENCUMBERED_DRAIN * dt
	else:
		s = stamina + STAMINA_REGEN * dt
	v.stamina = clampf(s, 0.0, max_stamina)
	return v


## New vitals with `cost` stamina spent, or null if there isn't enough.
func spend_stamina(cost: float) -> Vitals:
	if stamina < cost:
		return null
	var v := copy()
	v.stamina -= cost
	return v
