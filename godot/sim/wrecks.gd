## Derelicts: the hulls of the Holders' ships, crashed across every world. Each lies where the seed puts
## it, holds a little rare salvage and one of the Holders' logs, and can be looted once. Pure.
class_name Wrecks
extends RefCounted

const PER_WORLD := 6
const REACH := 5.0


## The wrecks of a body: [{id, x, z, yaw, log}].
static func of(gen: TerrainGen) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.world_seed, gen.body, "wrecks"])
	var logs := HolderLogs.for_body(gen.body)
	var out: Array[Dictionary] = []
	for i in PER_WORLD:
		var a := rng.randf() * TAU
		var r := rng.randf_range(250.0, TerrainGen.RADIUS - 150.0)
		# On a void body, slide in along the line until the wreck lies on a shard.
		while gen.void_at(cos(a) * r, sin(a) * r) and r > 200.0:
			r -= 6.0
		out.append({"id": "%s:wreck:%d" % [gen.body, i], "x": cos(a) * r, "z": sin(a) * r, "yaw": rng.randf() * TAU, "log": logs[i] if i < logs.size() else ""})
	return out


## What a wreck gives, fixed per wreck.
static func salvage(id: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var table := {"circuit": [2, 5], "steel": [2, 4], "plate": [6, 12], "credits": [30, 90], "hydrogen_cell": [1, 3], "holder_relic": [0, 2]}
	var out := {}
	for item: String in table:
		out[item] = rng.randi_range(int(table[item][0]), int(table[item][1]))
	return out
