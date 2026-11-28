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
## Air alarms: low below this many seconds left, critical below the next.
const AIR_LOW := 30.0
const AIR_CRITICAL := 10.0
## The suit lamp's power comes from the suit: it uses this much more air outside, as a share of breathing.
const LAMP_DRAIN := 0.15
enum Air { FINE, LOW, CRITICAL }
const BREACH_MAX := 3

var health := 100.0
var max_health := 100.0
var stamina := 100.0
var max_stamina := 100.0
var oxygen := 100.0
var max_oxygen := 100.0
## Cracks in the suit, 0 … BREACH_MAX: each one leaks air as fast again as breathing uses it, until
## patched. Breathable air outside makes them harmless.
var breach := 0
## The suit's heat reserve (see Cold).
var heat := Cold.MAX
## Air used outside is scaled by this, set by the world: a dust storm clogs the suit's filters.
var air_scale := 1.0
## Air used outside is scaled by this too, set by the suit module fitted (see Modules.air).
var module_scale := 1.0
## The suit lamp is lit (VoidPlayer.set_lamp), costing LAMP_DRAIN.
var lamp := false


func copy() -> Vitals:
	var v := Vitals.new()
	v.health = health
	v.max_health = max_health
	v.stamina = stamina
	v.max_stamina = max_stamina
	v.oxygen = oxygen
	v.max_oxygen = max_oxygen
	v.breach = breach
	v.air_scale = air_scale
	v.module_scale = module_scale
	v.lamp = lamp
	v.heat = heat
	return v


## One step: oxygen drains outside breathable air (faster sprinting) and refills inside it; with none
## left you suffocate; health regenerates while breathing well; sprinting and carrying too much drain
## stamina, which otherwise recovers.
## The thermal reserve falls with `chill` and fills when `warm` or by `ease` (see Cold); empty, it hurts.
## `refill` (an oxygen relay) fills the air like breathable air, without its healing.
## `input` keys: dt, breathable, refill, sprinting, encumbered, dps (damage per second), health_regen, chill,
## warm, ease, stamina_scale (how fast stamina comes back, 1 normally).
func step(input: Dictionary) -> Vitals:
	var dt: float = input.dt
	var breathable: bool = input.get("breathable", false)
	var sprinting: bool = input.get("sprinting", false)
	var v := copy()
	if breathable or input.get("refill", false):
		v.oxygen = minf(max_oxygen, oxygen + O2_REFILL * dt)
	else:
		v.oxygen = maxf(0.0, oxygen - drain(sprinting) * dt)
	v.heat = Cold.step(heat, dt, float(input.get("chill", 0.0)), input.get("warm", false), float(input.get("ease", 0.0)))
	var h := health - (float(input.get("dps", 0.0)) + Cold.dps(v.heat)) * dt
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
		s = stamina + STAMINA_REGEN * float(input.get("stamina_scale", 1.0)) * dt
	v.stamina = clampf(s, 0.0, max_stamina)
	return v


## New vitals with `cost` stamina spent, or null if there isn't enough.
func spend_stamina(cost: float) -> Vitals:
	if stamina < cost:
		return null
	var v := copy()
	v.stamina -= cost
	return v


## Seconds until the air runs out at the current drain; INF while it refills.
func air_seconds(breathable: bool, sprinting: bool) -> float:
	if breathable:
		return INF
	return oxygen / drain(sprinting)


## Air used per second outside: breathing (harder sprinting), every crack leaking as much again, and the
## suit lamp a little more.
func drain(sprinting: bool) -> float:
	return O2_DRAIN * ((O2_SPRINT_MULT if sprinting else 1.0) + breach + (LAMP_DRAIN if lamp else 0.0)) * air_scale * module_scale


static func air_alarm(seconds: float) -> Air:
	if seconds < AIR_CRITICAL:
		return Air.CRITICAL
	if seconds < AIR_LOW:
		return Air.LOW
	return Air.FINE


## Seconds between alarm beeps: none when fine, quickening from 2 s at the low mark to 0.5 s at the
## critical one, then 0.25 s.
static func beep_every(seconds: float) -> float:
	match air_alarm(seconds):
		Air.CRITICAL:
			return 0.25
		Air.LOW:
			return lerpf(0.5, 2.0, (seconds - AIR_CRITICAL) / (AIR_LOW - AIR_CRITICAL))
	return INF
