## What you've seen of a world: a grid of cells over the whole body, each seen or not, so the map can
## show the land you've walked near and keep the rest dark. Saved packed as base64. Pure.
class_name Explore
extends RefCounted

const CELL := 32.0
const SIDE := 100
## You see this far around you as you walk (metres).
const SIGHT := 90.0


static func blank() -> PackedByteArray:
	var g := PackedByteArray()
	g.resize(SIDE * SIDE)
	g.fill(0)
	return g


static func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL) + SIDE / 2, floori(z / CELL) + SIDE / 2)


## Mark everything within `radius` of a point as seen; returns whether anything new was.
static func reveal(grid: PackedByteArray, x: float, z: float, radius: float) -> bool:
	var c := cell_of(x, z)
	var r := ceili(radius / CELL)
	var changed := false
	for i in range(c.x - r, c.x + r + 1):
		for j in range(c.y - r, c.y + r + 1):
			if i < 0 or j < 0 or i >= SIDE or j >= SIDE:
				continue
			var centre := Vector2((i - SIDE / 2 + 0.5) * CELL, (j - SIDE / 2 + 0.5) * CELL)
			if centre.distance_to(Vector2(x, z)) <= radius and grid[j * SIDE + i] == 0:
				grid[j * SIDE + i] = 1
				changed = true
	return changed


static func seen(grid: PackedByteArray, x: float, z: float) -> bool:
	var c := cell_of(x, z)
	return c.x >= 0 and c.y >= 0 and c.x < SIDE and c.y < SIDE and grid[c.y * SIDE + c.x] == 1


## Eight cells to a byte, then base64: a whole world's map in under 2 KB of save.
static func encode(grid: PackedByteArray) -> String:
	var packed := PackedByteArray()
	packed.resize(ceili(grid.size() / 8.0))
	packed.fill(0)
	for i in grid.size():
		if grid[i] == 1:
			packed[i / 8] |= 1 << (i % 8)
	return Marshalls.raw_to_base64(packed)


## Back from a save; null if it isn't a grid of the right size.
static func decode(text: String) -> Variant:
	var packed := Marshalls.base64_to_raw(text)
	if packed.size() != ceili(SIDE * SIDE / 8.0):
		return null
	var grid := blank()
	for i in grid.size():
		grid[i] = (packed[i / 8] >> (i % 8)) & 1
	return grid
