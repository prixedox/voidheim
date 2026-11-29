## Expeditions against the air: how far you can still walk and make it back to air (the pod, a sealed
## room, an oxygen relay), counting the spare canisters you carry. The HUD shows it as metres to spare,
## and warns once it falls short, so running out of air is a mistake you saw coming. Pure.
class_name Expedition
extends RefCounted

## An oxygen relay refills suits this close (m).
const RELAY_REACH := 8.0
## Air in one oxygen canister; one is switched in by itself when the suit falls to Vitals.AIR_CRITICAL.
const CANISTER_AIR := 40.0
## A rover's air tank, in suit oxygen (five canisters' worth).
const ROVER_TANK := 200.0
## How fast an oxygen relay or the pod tops a rover's tank up (oxygen per second).
const TANK_REFILL := 10.0
## Below this many metres to spare, the HUD warns you to turn back.
const TURN_BACK := 40.0


## Seconds of air in the suit and the spare canisters, at `drain` per second (INF when nothing drains).
static func air_with_spares(oxygen: float, canisters: int, drain: float) -> float:
	return INF if drain <= 0.0 else (oxygen + canisters * CANISTER_AIR) / drain


## Metres you can still walk and reach air `home` metres away at `speed`, with `air_seconds` left: negative
## once you can't make it back. INF while nothing drains.
static func spare(air_seconds: float, speed: float, home: float) -> float:
	return INF if air_seconds == INF else air_seconds * speed - home


## Oxygen a rover's tank gives the suit of whoever sits in it this step: it fills the suit as breathable
## air would, never more than the suit lacks or the tank holds. Flying with an empty tank, or none, the
## suit drains as it does outside.
static func tank_gives(tank: float, suit_lacks: float, dt: float) -> float:
	return clampf(minf(Vitals.O2_REFILL * dt, suit_lacks), 0.0, tank)


## A ship's air tank holding at most `capacity`, after `dt` seconds parked by a relay or the pod.
static func tank_topped(tank: float, dt: float, capacity: float = ROVER_TANK) -> float:
	return minf(capacity, tank + TANK_REFILL * dt)


## Whether a spare canister should go in now: out of air's reach, with the suit nearly empty.
static func switch_canister(air_seconds: float, canisters: int) -> bool:
	return canisters > 0 and air_seconds != INF and air_seconds < Vitals.AIR_CRITICAL
