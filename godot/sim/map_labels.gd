## v14 Z1: where the world map writes each marker's label so none lies over another. Labels are placed most
## important first, each trying the right of its dot, then the left, above and below; one with no free
## place is left off (its dot stays). Pure: the map passes each label's size as its font measures it.
class_name MapLabels
extends RefCounted

## Gap between a dot and its label, and the text's height over its baseline and depth under it (px).
const GAP := 8.0
const RISE := 12.0
const DROP := 4.0


## For each dot at `anchors[i]` with a label `sizes[i]` (px; zero for none), the label's baseline start, or
## null where it is left off. `order` lists the indices most important first.
static func place(anchors: Array[Vector2], sizes: Array[Vector2], order: Array[int]) -> Array:
	var out := []
	out.resize(anchors.size())
	var taken: Array[Rect2] = []
	for i: int in order:
		var w := sizes[i].x
		if w <= 0.0:
			continue
		var a := anchors[i]
		for at: Vector2 in [a + Vector2(GAP, 5.0), a + Vector2(-GAP - w, 5.0), a + Vector2(-w / 2.0, -GAP - DROP), a + Vector2(-w / 2.0, GAP + RISE)]:
			var box := rect(at, sizes[i])
			if not taken.any(func(t: Rect2) -> bool: return t.intersects(box)):
				taken.append(box)
				out[i] = at
				break
	return out


## The box a label written from baseline start `at` covers.
static func rect(at: Vector2, size: Vector2) -> Rect2:
	return Rect2(at.x, at.y - RISE, size.x, RISE + DROP)
