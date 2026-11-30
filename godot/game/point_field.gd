## The world's points of interest (see Points), built as you come near and freed as you leave: a few
## hundred lie across a world, only the handful around you stand as nodes.
class_name PointField
extends Node3D

## Built within this far of you, freed past LEAVE (m); the gap keeps one at the edge from flickering.
const SHOW := 260.0
const LEAVE := 320.0

var points: Array[Dictionary]
## id -> PointOfInterest standing now.
var built := {}
var _gen: TerrainGen
var _searched: PackedStringArray


func _init(gen: TerrainGen, all: Array[Dictionary], searched_ids: PackedStringArray) -> void:
	_gen = gen
	points = all
	_searched = searched_ids


## Stand up the points near `at` and free the far ones.
func refresh(at: Vector3) -> void:
	for p in points:
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d < SHOW and not built.has(p.id):
			var node := PointOfInterest.new(p.id, p.kind)
			# Sunk to the lowest ground under it, so it never floats on a slope.
			var ground := _gen.height(p.x, p.z)
			for i in 4:
				var q := Vector2(p.x, p.z) + Vector2.from_angle(TAU * i / 4.0) * 0.8
				ground = minf(ground, _gen.height(q.x, q.y))
			node.position = Vector3(p.x, ground - 0.05, p.z)
			node.rotation.y = p.yaw
			add_child(node)
			built[p.id] = node
			if _searched.has(p.id):
				node.searched()
		elif d > LEAVE and built.has(p.id):
			(built[p.id] as Node).queue_free()
			built.erase(p.id)


## The point `id` has been searched (here or by anyone in the world).
## The field note point `id` holds (see Points.of), or "".
func note_of(id: String) -> String:
	for p in points:
		if p.id == id:
			return p.note
	push_error("PointField.note_of: no point %s" % id)
	return ""


func mark_searched(id: String) -> void:
	if not _searched.has(id):
		_searched.append(id)
	if built.has(id):
		(built[id] as PointOfInterest).searched()


## The point someone at `at` can search (Points.can_search, with `slack`), or {}.
func searchable(at: Vector3, slack: float) -> Dictionary:
	for p in points:
		if Points.can_search(p, at, slack):
			return p
	return {}


## The point within `reach` of `at`, or {}.
func near(at: Vector3, reach: float) -> Dictionary:
	for p in points:
		if Vector2(p.x - at.x, p.z - at.z).length() < reach:
			return p
	return {}
