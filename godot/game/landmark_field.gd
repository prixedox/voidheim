## The world's landmarks (see Landmarks), from art/landmarks.glb (tools/blender/landmarks.py): each a static
## body with the model's own shape for collision, sunk to the lowest ground under it so it never floats on
## a slope, painted in the world's rock colour.
class_name LandmarkField
extends Node3D

## Past this far landmarks are hidden (m); they stand out against the sky well before it.
const DRAW_DISTANCE := 2600.0

static var _meshes := {}
static var _shapes := {}


func _init(gen: TerrainGen, marks: Array[Dictionary], tint: Color) -> void:
	if _meshes.is_empty():
		var scene := (load("res://art/landmarks.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(mi.name)] = mi.mesh
			_shapes[String(mi.name)] = mi.mesh.create_trimesh_shape()
		scene.free()
	var stone := Surface.material(Surface.Pattern.ROCK, (Color(0.42, 0.39, 0.37) * tint).clamp(), 0.9, 0.0, 6.0)
	for m: Dictionary in marks:
		assert(_meshes.has(m.kind), "landmarks.glb has no %s" % m.kind)
		var body := StaticBody3D.new()
		var reach := Landmarks.footprint(m.kind, float(m.size)) * 0.6
		var ground := gen.height(m.x, m.z)
		for i in 6:
			var p := Vector2(m.x, m.z) + Vector2.from_angle(TAU * i / 6.0) * reach
			ground = minf(ground, gen.height(p.x, p.y))
		body.position = Vector3(m.x, ground, m.z)
		body.rotation.y = m.yaw
		body.scale = Vector3.ONE * float(m.size)
		var mesh := MeshInstance3D.new()
		mesh.mesh = _meshes[m.kind]
		mesh.material_override = stone
		mesh.visibility_range_end = DRAW_DISTANCE
		body.add_child(mesh)
		var col := CollisionShape3D.new()
		col.shape = _shapes[m.kind]
		body.add_child(col)
		add_child(body)
