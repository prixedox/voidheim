## Beds: where you wake after a fall, and sleeping through the night. Pure.
class_name Rest
extends RefCounted

## Daylight a night's sleep wakes you at.
const WAKE_LIGHT := 0.4
## Too light to sleep above this.
const SLEEP_DARK := 0.2


static func can_sleep(t: float, body: String) -> bool:
	return SkyCycle.daylight_at(t, body) <= SLEEP_DARK


## The sky time a sleep begun at `t` wakes at: the morning's first light of WAKE_LIGHT.
static func wake_at(t: float, body: String) -> float:
	var at := t
	while SkyCycle.daylight_at(at, body) < WAKE_LIGHT and at < t + SkyCycle.DAY_SECONDS:
		at += 5.0
	return at
