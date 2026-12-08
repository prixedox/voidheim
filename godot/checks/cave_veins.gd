## Ore veins sit in the rock of every cave layout (v14 V1): each lump of the Vein material in the cave models
## (art/cave*.glb, tools/blender/cave.py) is centred in the wall, not out in a hall's open air where another
## hall carved its wall away (cave_b's floating orange disc).
extends RefCounted

## How far a vein's centre may stand out of the rock into a hall (m): its roughened lump, not a float.
const OUT_OF_ROCK := 0.3


func run(_main: Node) -> String:
	for layout in RegionFeatures.CAVE_LAYOUTS.size():
		var model: String = RegionFeatures.CAVE_LAYOUTS[layout].model
		var veins := lumps(load(model) as PackedScene, "Vein")
		if veins.is_empty():
			return "%s has no veins" % model
		for centre: Vector3 in veins:
			var gap := RegionFeatures.hall_gap(Vector2(centre.x, centre.z), layout)
			print("vein %s at %s: %.2f m into the rock" % [model.get_file(), centre, gap])
			if gap < -OUT_OF_ROCK:
				return "a vein in %s floats %.1f m out in a hall at %s" % [model.get_file(), -gap, centre]
	return ""


## The centres of the separate lumps of material `mat` in `scene`'s meshes (their own frame).
static func lumps(scene: PackedScene, mat: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var root := scene.instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi.mesh
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s)
			if m == null or not m.resource_name.begins_with(mat):
				continue
			var arrays := mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			# Lumps are the triangles joined by shared (welded) points.
			var key := {}
			var parent := PackedInt32Array()
			parent.resize(verts.size())
			for i in verts.size():
				var k := verts[i].snapped(Vector3.ONE * 0.001)
				parent[i] = key.get(k, i)
				key[k] = parent[i]
			for t in range(0, idx.size(), 3):
				var a := _find(parent, idx[t])
				for j: int in [1, 2]:
					var b := _find(parent, idx[t + j])
					if a != b:
						parent[b] = a
			var sums := {}
			for i in verts.size():
				var r := _find(parent, i)
				if not sums.has(r):
					sums[r] = [Vector3.ZERO, 0]
				sums[r][0] += verts[i]
				sums[r][1] += 1
			for r: int in sums:
				out.append(mi.transform * (sums[r][0] / float(sums[r][1])))
	root.free()
	return out


static func _find(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i
