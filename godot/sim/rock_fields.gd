## Rock between the landmarks: boulder fields (clusters of 10 to 30 stones, a few big enough to stand
## behind) and rock raised in strata over the steepest ground, so a slope reads as cliff rather than smooth
## ground. Both are worked out per SQUARE of the world from the seed alone, so a square comes out the same
## whenever it is built (on any machine), and none of it needs the rest of the world. Pure.
class_name RockFields
extends RefCounted

## The world is built in squares this wide (m).
const SQUARE := 120.0
## A square holds a boulder field with this chance.
const FIELD_CHANCE := 0.35
## No boulders this close to the landing site (m).
const CLEAR := 90.0
## Stones from this size (m) up get collision; smaller ones you walk through.
const BIG := 1.6
## Steep ground is looked for every CLIFF_STEP metres; a rise of more than CLIFF_SLOPE per metre is cliff.
const CLIFF_STEP := 10.0
const CLIFF_SLOPE := 0.7
## Rock over a cell is a grid this many quads across; its strata are this tall (m).
const CLIFF_GRID := 16
const STRATA := 2.4


## The square holding (x, z).
static func square_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / SQUARE), floori(z / SQUARE))


## The boulders of square `sq`: [{x, z, size (m), yaw, tilt (radians off upright), stretch (per-axis
## scale)}], none within CLEAR of the landing site, off the world's edge, or within `keep_clear` (x, z,
## room) spots' room.
static func boulders(gen: TerrainGen, sq: Vector2i, keep_clear: Array[Vector3]) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.world_seed, gen.body, "boulders", sq.x, sq.y])
	var out: Array[Dictionary] = []
	if rng.randf() >= FIELD_CHANCE:
		return out
	var centre := Vector2((sq.x + rng.randf_range(0.25, 0.75)) * SQUARE, (sq.y + rng.randf_range(0.25, 0.75)) * SQUARE)
	var spread := rng.randf_range(6.0, 16.0)
	for k in rng.randi_range(10, 30):
		# Every stone rolls all its numbers before any is skipped, so skipping one never moves the rest.
		var at := centre + Vector2.from_angle(rng.randf() * TAU) * spread * sqrt(rng.randf())
		# Mostly small, a few big.
		var size := lerpf(0.5, 3.0, pow(rng.randf(), 2.5))
		var yaw := rng.randf() * TAU
		var tilt := rng.randf_range(0.0, 0.35)
		var stretch := Vector3(rng.randf_range(0.8, 1.3), rng.randf_range(0.6, 1.0), rng.randf_range(0.8, 1.3))
		if at.length() < CLEAR or at.length() > TerrainGen.RADIUS - 60.0:
			continue
		if keep_clear.any(func(p: Vector3) -> bool: return Vector2(p.x, p.y).distance_to(at) < p.z + size):
			continue
		out.append({"x": at.x, "z": at.y, "size": size, "yaw": yaw, "tilt": tilt, "stretch": stretch})
	return out


## The CLIFF_STEP cells (world indices) of square `sq` to clad in rock: every cell whose ground rises more
## than CLIFF_SLOPE per metre, and the cells round it, so the rock thins out into the ground around a cliff
## instead of ending at a cell's edge.
static func cliff_cells(gen: TerrainGen, sq: Vector2i) -> Array[Vector2i]:
	# shortcut: a void body's shard walls go unclad; cladding them all (about 230 ms a square) starves the
	# worker threads the ground is built on. Clad only walls near the pilot if they should read as rock.
	if gen.is_void():
		return []
	var n := int(SQUARE / CLIFF_STEP)
	var base := sq * n
	var steep := {}
	for i in range(-1, n + 1):
		for j in range(-1, n + 1):
			var c := base + Vector2i(i, j)
			var at := (Vector2(c) + Vector2(0.5, 0.5)) * CLIFF_STEP
			if at.length() < TerrainGen.RADIUS - 20.0 and slope_at(gen, at.x, at.y).length() > CLIFF_SLOPE:
				steep[c] = true
	var out: Array[Vector2i] = []
	for i in n:
		for j in n:
			var c := base + Vector2i(i, j)
			for k in 9:
				if steep.has(c + Vector2i(k % 3 - 1, k / 3 - 1)):
					out.append(c)
					break
	return out


## The rock over `cells`, as mesh arrays {verts, normals, colors, indices}: the ground raised along its own
## normal where it is steep, in strata that step out at their foot and lean back up to the next (bands of
## world height, so they run level round a hill as real strata do), broken by crags; where the ground is
## gentle it sinks under the ground. Colours carry the surface shader's wear: red, light (dark under each
## ledge), green, 1 less scuffing.
static func cliff_mesh(gen: TerrainGen, cells: Array[Vector2i]) -> Dictionary:
	var crags := FastNoiseLite.new()
	crags.seed = gen.world_seed
	crags.frequency = 0.09
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var g := CLIFF_GRID + 1
	var step := CLIFF_STEP / CLIFF_GRID
	for c in cells:
		var corner := Vector2(c) * CLIFF_STEP
		# Heights with a ring round the cell's grid, for the ground's slope and normal at every point.
		var w := g + 2
		var h := PackedFloat32Array()
		h.resize(w * w)
		for j in w:
			for i in w:
				h[j * w + i] = gen.height(corner.x + (i - 1) * step, corner.y + (j - 1) * step)
		var first := verts.size()
		for j in g:
			for i in g:
				var k := (j + 1) * w + (i + 1)
				var x := corner.x + i * step
				var z := corner.y + j * step
				var rise := Vector2(h[k + 1] - h[k - 1], h[k + w] - h[k - w]) / (2.0 * step)
				var up := Vector3(-rise.x, 1.0, -rise.y).normalized()
				var rock := smoothstep(CLIFF_SLOPE - 0.2, CLIFF_SLOPE + 0.15, rise.length())
				var s := h[k] / STRATA + 0.25 * crags.get_noise_2d(x * 0.3, z * 0.3)
				var b := s - floorf(s)
				var out := rock * (0.3 + 0.55 * (1.0 - b) * (1.0 - b) + 0.35 * crags.get_noise_3d(x, h[k], z)) - (1.0 - rock) * 0.4
				verts.append(Vector3(x, h[k], z) + up * out)
				colors.append(Color(0.45 + 0.55 * b, 1.0 - 0.5 * rock * smoothstep(0.85, 1.0, b), 1.0, 1.0))
		# The raised surface's own normals, so ledges catch the light.
		for j in g:
			for i in g:
				var dx := verts[first + j * g + mini(i + 1, g - 1)] - verts[first + j * g + maxi(i - 1, 0)]
				var dz := verts[first + mini(j + 1, g - 1) * g + i] - verts[first + maxi(j - 1, 0) * g + i]
				var n := dz.cross(dx).normalized()
				normals.append(n if n.y >= 0.0 else -n)
		for j in CLIFF_GRID:
			for i in CLIFF_GRID:
				var a := first + j * g + i
				indices.append_array([a, a + 1, a + g, a + 1, a + g + 1, a + g])
	return {"verts": verts, "normals": normals, "colors": colors, "indices": indices}


## The ground's rise per metre at (x, z) as a flat vector pointing uphill.
static func slope_at(gen: TerrainGen, x: float, z: float) -> Vector2:
	var d := 2.0
	return Vector2(gen.height(x + d, z) - gen.height(x - d, z), gen.height(x, z + d) - gen.height(x, z - d)) / (2.0 * d)
