## Terrain landmarks: mesas, rock arches and spires placed by the seed on a jittered grid across a world,
## so the plains have shapes to steer by. None crowd the landing site or anything given to keep clear
## (lairs, wrecks). Pure.
class_name Landmarks
extends RefCounted

## One landmark at most per square this wide (m), with this chance; none within CLEAR of the landing site.
const CELL := 220.0
const CHANCE := 0.6
const CLEAR := 110.0
## kind -> [weight, smallest and largest scale (m per model unit), footprint (model units from the centre)]
const KINDS := {
	"mesa": [0.35, 24.0, 46.0, 1.3],
	"arch": [0.3, 14.0, 24.0, 0.9],
	"spire": [0.35, 14.0, 30.0, 0.4],
}


## The landmarks of the world `gen` makes: [{kind, x, z, yaw, size}]. `keep_clear` are [x, z] spots that
## nothing may cover (a little room is left round each).
static func of(gen: TerrainGen, keep_clear: Array[Vector2]) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.world_seed, gen.body, "landmarks"])
	var out: Array[Dictionary] = []
	var cells := ceili(TerrainGen.RADIUS / CELL)
	for i in range(-cells, cells):
		for j in range(-cells, cells):
			# Rolled for every square, so one being skipped never shifts the rest.
			var roll := rng.randf()
			var kind := _pick(rng.randf())
			var at := Vector2((i + rng.randf_range(0.15, 0.85)) * CELL, (j + rng.randf_range(0.15, 0.85)) * CELL)
			var size := rng.randf_range(float(KINDS[kind][1]), float(KINDS[kind][2]))
			var yaw := rng.randf() * TAU
			if roll >= CHANCE or at.length() > TerrainGen.RADIUS - 120.0 or at.length() < CLEAR or gen.void_at(at.x, at.y):
				continue
			var reach := footprint(kind, size)
			if keep_clear.any(func(p: Vector2) -> bool: return p.distance_to(at) < reach + 25.0):
				continue
			out.append({"kind": kind, "x": at.x, "z": at.y, "yaw": yaw, "size": size})
	return out


## How far from its centre a landmark reaches (m).
static func footprint(kind: String, size: float) -> float:
	return float(KINDS[kind][3]) * size


static func _pick(roll: float) -> String:
	var total := 0.0
	for kind: String in KINDS:
		total += float(KINDS[kind][0])
		if roll < total:
			return kind
	return KINDS.keys().back()
