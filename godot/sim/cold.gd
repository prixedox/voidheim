## Cold: night outside drains the suit's heat reserve; a heater close by, a sealed room, the pod or a
## ship's cabin fill it again, and sunlight slowly. Empty, the cold takes your health. Warming the planet
## weakens the cold until, by the Ice Thaw, nights no longer bite, so terraforming is survival, not only
## a score. Pure.
class_name Cold
extends RefCounted

const MAX := 100.0
## Reserve lost per second outside at deepest night on a planet not yet warmed.
const CHILL := 0.8
## Reserve gained per second near warmth, and in full sunlight.
const WARM := 12.0
const SUN := 0.6
## Health lost per second with the reserve empty.
const DPS := 2.0
## Planet Heat at which nights stop chilling the suit (about the Ice Thaw).
const ENDS_AT_HEAT := 3000.0
## A heater warms you this close (m).
const HEATER_REACH := 7.0
## How bitter each landable body's nights are: Cinder never chills, Rime bites harder.
const BODY := {"outhold": 1.0, "cinder": 0.0, "rime": 1.5}


## Reserve lost per second outside: `daylight` 0 (night) … 1, `heat` the planet's Heat value.
static func chill(daylight: float, heat: float, body: String) -> float:
	return CHILL * (1.0 - daylight) * (1.0 - smoothstep(0.0, ENDS_AT_HEAT, heat)) * float(BODY[body])


## The reserve `dt` seconds on.
static func step(reserve: float, dt: float, chill_rate: float, warm: bool, daylight: float) -> float:
	var gain := WARM if warm else SUN * daylight - chill_rate
	return clampf(reserve + gain * dt, 0.0, MAX)


## Health lost per second at this reserve.
static func dps(reserve: float) -> float:
	return DPS if reserve <= 0.0 else 0.0


## Seconds until the reserve runs out at this rate; INF when it doesn't fall.
static func seconds_left(reserve: float, chill_rate: float, warm: bool, daylight: float) -> float:
	var loss := 0.0 if warm else chill_rate - SUN * daylight
	return INF if loss <= 0.0 else reserve / loss
