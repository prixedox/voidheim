## Raids: some nights, a swarm comes for a base with air in it. Which nights is fixed by the seed; how
## big and what comes grows with the bosses you've beaten. Pure.
class_name Raids
extends RefCounted

## About one night in three brings a raid, once you have a base.
const CHANCE := 0.33
## The swarm gathers this far from the base (metres).
const DISTANCE := 45.0
## Raids only come while a player is this close to the base (metres).
const HOME := 60.0


## The creatures of a night's raid on a body, or [] for a quiet night.
static func for_night(world_seed: int, day: int, body: String, beaten: int) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, day, body, "raid"])
	var out: Array[String] = []
	if day < 2 or rng.randf() >= CHANCE:
		return out
	var small: String = {"outhold": "crawler", "cinder": "ember_crawler", "rime": "ice_crawler"}[body]
	var big: String = {"outhold": "stalker", "cinder": "magma_stalker", "rime": "frost_stalker"}[body]
	for i in 3 + beaten * 2:
		out.append(small)
	for i in beaten:
		out.append(big)
	return out
