## v13 Z4, a daily rhythm: out by day, home by night, and a bed skips the night. Waking, the morning shows
## the colour gained since the last one: a card with the day and the world's share in colour against the
## last morning's (kept in the character's stats as "dawn:<body>"), and the air spots bloom out again. Pure.
class_name Daily
extends RefCounted


## The day number (1 on the first) at sky time `time`.
static func day(time: float) -> int:
	return floori(time / SkyCycle.DAY_SECONDS) + 1


## The last morning's share in colour on `body`, or -1 before the first morning.
static func last_dawn(stats: Dictionary, body: String) -> float:
	return float(stats.get("dawn:" + body, -1.0))


## `stats` with this morning's `share` in colour on `body` kept for the next.
static func keep_dawn(stats: Dictionary, body: String, share: float) -> Dictionary:
	stats["dawn:" + body] = clampf(share, 0.0, 1.0)
	return stats


## The morning card: "MORNING, DAY 12" and "Outhold is 0.84 % in colour, +0.12 % since the last morning".
static func morning_text(world: String, day_no: int, share: float, before: float) -> String:
	var line := "%s is %s in colour" % [world, Breath.pct_text(share)]
	if before >= 0.0:
		var gain := share - before
		line += (", +%s since the last morning" % Breath.pct_text(gain)) if gain > 0.00001 else ", no more than the last morning"
	return "MORNING, DAY %d\n%s." % [day_no, line]
