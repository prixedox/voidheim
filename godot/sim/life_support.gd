## Life support: oxygen generators and relays draw power first, before factory and terraforming machines.
## The pod's own reactor carries POD_POWER of it, enough for one generator, so a new base never fails; a
## bigger one leans on the grid, and when the grid falls short (night, a storm over the panels, no
## batteries) the rooms' air runs down on a clock, with an alarm, and comes back with the power. A meteor
## can knock a machine offline; it is repaired by hand. Nothing is destroyed. Pure.
class_name LifeSupport
extends RefCounted

## kW each life-support machine draws.
const POWER := {"o2_generator": 5.0, "o2_relay": 3.0}
## What the pod's reactor gives life support, and only life support (kW).
const POD_POWER := 6.0
## The rooms' air: full, how fast it runs down with no power at all, and how fast it refills when life
## support is fully powered (per second). A full reserve lasts ROOM_AIR / ROOM_DRAIN seconds unpowered.
const ROOM_AIR := 100.0
const ROOM_DRAIN := 100.0 / 180.0
const ROOM_FILL := 100.0 / 30.0
## A meteor landing this close to a machine knocks it offline (m); repairing one costs this.
const KNOCK_REACH := 4.0
const REPAIR_COST := {"plate": 1, "wire": 2}


## Machines a meteor can knock offline: life support, power and terraforming.
static func knockable(kind: String) -> bool:
	return POWER.has(kind) or Factory.SOURCES.has(kind) or Terraform.MACHINES.has(kind)


## kW life support draws for the machines built ({kind: n}).
static func demand(built: Dictionary) -> float:
	var kw := 0.0
	for kind: String in POWER:
		kw += float(POWER[kind]) * int(built.get(kind, 0))
	return kw


## What life support needs from the grid once the pod's share is used.
static func from_grid(life: float) -> float:
	return maxf(0.0, life - POD_POWER)


## Shares of demand met, life support first: `met` is the kW the grid delivered (batteries included) to
## `life_grid` (life support's grid draw) plus `other`. Returns {life, other}, each 0 … 1.
static func split(life: float, life_grid: float, other: float, met: float) -> Dictionary:
	var to_life := minf(met, life_grid)
	var life_share := 1.0 if life <= 0.0 else clampf((minf(life, POD_POWER) + to_life) / life, 0.0, 1.0)
	var other_share := 1.0 if other <= 0.0 else clampf((met - to_life) / other, 0.0, 1.0)
	return {"life": life_share, "other": other_share}


## The rooms' air `dt` seconds on, with life support at `share`: it refills only when fully powered and
## runs down as far as the power falls short.
static func step(reserve: float, share: float, dt: float) -> float:
	var rate := ROOM_FILL if share >= 1.0 else -ROOM_DRAIN * (1.0 - share)
	return clampf(reserve + rate * dt, 0.0, ROOM_AIR)


## Seconds until the rooms' air runs out; INF while it doesn't fall.
static func seconds_left(reserve: float, share: float) -> float:
	return INF if share >= 1.0 else reserve / (ROOM_DRAIN * (1.0 - share))
