## The cockpit's cabin floor isn't orange (v14 V2): its trim (the Trim material of art/ships.glb's cockpit,
## tools/blender/ships.py) is a band round the edge, so no orange faces up inside it, where the sun through
## the canopy made a whole orange floor glare in the pilot's view.
extends RefCounted

## The cabin: the middle of the block this share across (of its width).
const CABIN := 0.8


func run(_main: Node) -> String:
	var root := (load("res://art/ships.glb") as PackedScene).instantiate()
	var mi := root.find_child("cockpit", true, false) as MeshInstance3D
	if mi == null:
		root.free()
		return "ships.glb has no cockpit"
	var mesh := mi.mesh
	var box := mesh.get_aabb()
	var inside := 0.0
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s)
		if m == null or not m.resource_name.begins_with("Trim"):
			continue
		var arrays := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for t in range(0, idx.size(), 3):
			var a := v[idx[t]]
			var b := v[idx[t + 1]]
			var c := v[idx[t + 2]]
			var n := (b - a).cross(c - a)
			var mid := (a + b + c) / 3.0
			var centre := box.get_center()
			if absf(n.normalized().y) > 0.9 and absf(mid.x - centre.x) < box.size.x * CABIN / 2 and absf(mid.z - centre.z) < box.size.z * CABIN / 2:
				inside += n.length() / 2.0
	root.free()
	print("orange facing up inside the cabin: %.3f m2" % inside)
	if inside > 0.01:
		return "the cockpit's cabin floor is %.2f m2 of orange trim" % inside
	return ""
