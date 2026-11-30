## Blueprints: a copy of part of a base or factory, kept relative to the corner it was copied from, which
## turns in quarter turns and is laid down whole somewhere else. Pure.
##
## A blueprint is {relative key: piece}, where a piece is what VoidBuild keeps ({kind, y, dir, recipe...})
## with y made relative to the lowest piece copied. Keys follow VoidBuild's: "cell:x:z", "roof:x:z",
## "device:x:z", "stair:x:z", "fac:x:z" sit on cell x,z; "h:x:z" is the edge on the -z side of cell x,z and
## "v:x:z" the edge on its -x side; above the ground storey each ends in ":level", which a copy keeps.
class_name Blueprint
extends RefCounted

## The most pieces one blueprint holds: enough for a big room or a factory line, few enough to place at once.
const MAX_PIECES := 160
## Piece data that only makes sense where it was: a miner's deposit, when life began, a fault.
const LOCAL := ["ore", "since", "offline"]


## The pieces of `pieces` ({key: piece}) within the cells from `a` to `b` (either corners) and on the edges
## round and between them.
static func copy(pieces: Dictionary, a: Vector2i, b: Vector2i) -> Dictionary:
	var lo := Vector2i(mini(a.x, b.x), mini(a.y, b.y))
	var hi := Vector2i(maxi(a.x, b.x), maxi(a.y, b.y))
	var out := {}
	var floor_y := INF
	for key: String in pieces:
		var parts := key.split(":")
		var c := Vector2i(int(parts[1]), int(parts[2]))
		var inside: bool
		match parts[0]:
			"h":
				inside = c.x >= lo.x and c.x <= hi.x and c.y >= lo.y and c.y <= hi.y + 1
			"v":
				inside = c.x >= lo.x and c.x <= hi.x + 1 and c.y >= lo.y and c.y <= hi.y
			_:
				inside = c.x >= lo.x and c.x <= hi.x and c.y >= lo.y and c.y <= hi.y
		if not inside:
			continue
		var piece: Dictionary = (pieces[key] as Dictionary).duplicate()
		for field: String in LOCAL:
			piece.erase(field)
		out[VoidBuild.at_level("%s:%d:%d" % [parts[0], c.x - lo.x, c.y - lo.y], VoidBuild.level_of(key))] = piece
		floor_y = minf(floor_y, float(piece.y))
	for key: String in out:
		out[key].y = float(out[key].y) - floor_y
	return out


## `bp` turned a quarter turn clockwise seen from above, `turns` times, about its corner.
static func rotated(bp: Dictionary, turns: int) -> Dictionary:
	var out := bp
	for t in posmod(turns, 4):
		var next := {}
		for key: String in out:
			var parts := key.split(":")
			var x := int(parts[1])
			var z := int(parts[2])
			var piece: Dictionary = (out[key] as Dictionary).duplicate()
			if piece.has("dir"):
				piece.dir = (int(piece.dir) + 1) % 4
			# A point (x, z) goes to (-z, x): a cell to the one whose -x, -z corner lands there, an edge
			# along x becomes one along z and back.
			var to: String
			match parts[0]:
				"h":
					to = "v:%d:%d" % [-z, x]
				"v":
					to = "h:%d:%d" % [-z - 1, x]
				_:
					to = "%s:%d:%d" % [parts[0], -z - 1, x]
			next[VoidBuild.at_level(to, VoidBuild.level_of(key))] = piece
		out = next
	return out


## `bp`'s keys moved to sit with its corner at cell `origin`.
static func placed(bp: Dictionary, origin: Vector2i) -> Dictionary:
	var out := {}
	for key: String in bp:
		var parts := key.split(":")
		out[VoidBuild.at_level("%s:%d:%d" % [parts[0], int(parts[1]) + origin.x, int(parts[2]) + origin.y], VoidBuild.level_of(key))] = bp[key]
	return out


## What laying down `bp` costs.
static func cost(bp: Dictionary) -> Dictionary:
	var out := {}
	for key: String in bp:
		out = Inventory.merge(out, VoidBuild.PIECES[bp[key].kind].cost)
	return out
