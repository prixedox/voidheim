## The crashed landing pod: shelter at the start. Its life support keeps a bubble of breathable air around
## it, where oxygen refills and wounds heal.
class_name Pod
extends StaticBody3D

const AIR_RADIUS := 12.0


func _ready() -> void:
	var hull := Hull.material(Color(0.86, 0.87, 0.88), 0.8, 0.3, 0.4, 0.5)
	var scorch := Hull.material(Color(0.12, 0.1, 0.09), 0.5, 0.2, 0.9, 1.0)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.3, 1.0, 0.8)
	glow.emission_enabled = true
	glow.emission = Color(0.3, 1.0, 0.8)
	glow.emission_energy_multiplier = 2.5
	var paint := {"Hull": hull, "Scorch": scorch, "Glow": glow, "Dark": Hull.material(Color(0.28, 0.28, 0.29), 0.6, 0.5, 0.5, 0.5),
		"Accent": Hull.material(Color(0.95, 0.45, 0.08), 0.8, 0.2, 0.5, 0.5)}
	var parts := _parts()
	# Half buried and tipped over: the pod modelled in Blender (tools/blender/pod.py).
	var body := _dressed(parts.pod, paint)
	body.rotation = Vector3(0.0, 0.4, 1.25)
	body.position = Vector3(0, 1.0, 0)
	add_child(body)
	# Torn-off plating strewn around, half buried.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 7:
		var d := _dressed(parts.pod_plate, {"Hull": hull if i % 3 == 0 else scorch})
		d.scale = Vector3.ONE * rng.randf_range(0.5, 1.2)
		var a := rng.randf() * TAU
		var r := rng.randf_range(3.5, 9.0)
		d.position = Vector3(cos(a) * r, 0.0, sin(a) * r)
		d.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))
		add_child(d)
	# Its light: soft, falling off well before the edge of the air it keeps, not a hard-edged pool.
	var light := OmniLight3D.new()
	light.light_color = Color(0.4, 1.0, 0.85)
	light.light_energy = 1.2
	light.omni_range = AIR_RADIUS * 0.8
	light.omni_attenuation = 2.2
	light.position = Vector3(0, 2.5, 0)
	add_child(light)
	# The cone's own hull, legs and all: a capsule can't fit a squat cone.
	var col := CollisionShape3D.new()
	col.shape = (parts.pod as Mesh).create_convex_shape()
	col.rotation = body.rotation
	col.position = body.position
	add_child(col)


func breathable_at(point: Vector3) -> bool:
	return point.distance_to(global_position) < AIR_RADIUS


## The pod's meshes from art/pod.glb by name.
func _parts() -> Dictionary:
	var scene := (preload("res://art/pod.glb") as PackedScene).instantiate()
	var out := {}
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		out[String(mi.name)] = mi.mesh
	scene.free()
	assert(out.has("pod") and out.has("pod_plate"), "pod.glb lacks its parts: %s" % [out.keys()])
	return out


## An instance of `mesh` with each material slot painted from `paint` (slot name -> material).
func _dressed(mesh: Mesh, paint: Dictionary) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	for i in mesh.get_surface_count():
		var slot := mesh.surface_get_material(i).resource_name
		assert(paint.has(slot), "no paint for slot %s of %s" % [slot, mesh.resource_name])
		m.set_surface_override_material(i, paint[slot])
	return m
