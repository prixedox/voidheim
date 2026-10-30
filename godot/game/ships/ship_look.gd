## How each ship block looks, built from primitives: armour panels, a cockpit with a canopy, thrusters
## with a nozzle and a flame that shows when firing, a gyro ball, a battery, cargo, landing legs.
class_name ShipLook
extends RefCounted

static var _mats := {}


static func block(kind: String, dir: int) -> Node3D:
	var root := Node3D.new()
	var b := Ship.BLOCK
	match kind:
		"armor":
			_box(root, Vector3.ONE * b * 0.98, Vector3.ZERO, _mat("hull"))
			_box(root, Vector3(b * 0.99, 0.08, b * 0.99), Vector3(0, b * 0.25, 0), _mat("seam"))
		"cockpit":
			_box(root, Vector3(b * 0.98, b * 0.6, b * 0.98), Vector3(0, -b * 0.19, 0), _mat("hull"))
			_box(root, Vector3(b * 0.9, b * 0.36, b * 0.7), Vector3(0, b * 0.28, -b * 0.1), _mat("glass"))
			_box(root, Vector3(b * 0.98, 0.12, b * 0.98), Vector3(0, b * 0.11, 0), _mat("trim"))
		"ion_thruster", "atmo_thruster", "hydrogen_thruster":
			var pivot := Node3D.new()
			pivot.basis = _towards(Ship.AXES[dir])
			root.add_child(pivot)
			_box(pivot, Vector3(b * 0.8, b * 0.4, b * 0.8), Vector3(0, b * 0.25, 0), _mat("hull"))
			var nozzle := CylinderMesh.new()
			nozzle.top_radius = b * (0.25 if kind == "ion_thruster" else 0.32)
			nozzle.bottom_radius = b * (0.4 if kind == "ion_thruster" else 0.46)
			nozzle.height = b * 0.6
			_mesh(pivot, nozzle, Vector3(0, -b * 0.2, 0), _mat("ion" if kind == "ion_thruster" else "dark"))
			# The flame hangs off the nozzle in its own holder, named so ShipBody can find and show it.
			var holder := Node3D.new()
			holder.name = "Flame"
			holder.basis = pivot.basis
			holder.visible = false
			root.add_child(holder)
			var cone := CylinderMesh.new()
			cone.top_radius = b * 0.3
			cone.bottom_radius = 0.0
			cone.height = b * 1.6
			var flame := MeshInstance3D.new()
			flame.mesh = cone
			flame.material_override = _mat("flame_" + kind)
			flame.position = Vector3(0, -b * 1.3, 0)
			flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(flame)
		"gyro":
			_box(root, Vector3.ONE * b * 0.9, Vector3.ZERO, _mat("dark"))
			var ball := SphereMesh.new()
			ball.radius = b * 0.42
			ball.height = b * 0.84
			_mesh(root, ball, Vector3.ZERO, _mat("trim"))
		"battery":
			_box(root, Vector3.ONE * b * 0.95, Vector3.ZERO, _mat("dark"))
			for i in 3:
				_box(root, Vector3(b * 0.7, 0.1, 0.05), Vector3(0, -b * 0.25 + i * b * 0.25, b * 0.48), _mat("glow"))
		"reactor":
			_box(root, Vector3.ONE * b * 0.95, Vector3.ZERO, _mat("hull"))
			var core := CylinderMesh.new()
			core.top_radius = b * 0.3
			core.bottom_radius = b * 0.3
			core.height = b * 0.99
			_mesh(root, core, Vector3.ZERO, _mat("glow"))
		"cargo":
			_box(root, Vector3.ONE * b * 0.97, Vector3.ZERO, _mat("cargo"))
		"hydrogen_tank":
			var tank := CapsuleMesh.new()
			tank.radius = b * 0.45
			tank.height = b * 0.98
			_mesh(root, tank, Vector3.ZERO, _mat("hull"))
		"wheel":
			_box(root, Vector3(b * 0.5, b * 0.3, b * 0.5), Vector3(0, b * 0.15, 0), _mat("dark"))
			var tyre := CylinderMesh.new()
			tyre.top_radius = b * 0.42
			tyre.bottom_radius = b * 0.42
			tyre.height = b * 0.35
			tyre.radial_segments = 16
			var t := MeshInstance3D.new()
			t.mesh = tyre
			t.material_override = _mat("tyre")
			t.rotation.z = PI / 2
			t.position = Vector3(0, -b * 0.25, 0)
			root.add_child(t)
			var hub := CylinderMesh.new()
			hub.top_radius = b * 0.18
			hub.bottom_radius = b * 0.18
			hub.height = b * 0.37
			var h := MeshInstance3D.new()
			h.mesh = hub
			h.material_override = _mat("trim")
			h.rotation.z = PI / 2
			h.position = t.position
			root.add_child(h)
		"connector":
			_box(root, Vector3(b * 0.9, b * 0.9, b * 0.9), Vector3.ZERO, _mat("dark"))
			var ring := TorusMesh.new()
			ring.inner_radius = b * 0.28
			ring.outer_radius = b * 0.4
			for axis: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
				for s: float in [-1.0, 1.0]:
					var r := MeshInstance3D.new()
					r.mesh = ring
					r.material_override = _mat("trim")
					r.position = axis * s * b * 0.46
					# A torus lies flat in xz; stand it up to face along its axis.
					r.basis = Basis(Quaternion(Vector3.UP, axis)) if axis != Vector3.UP else Basis()
					root.add_child(r)
		"landing_gear":
			_box(root, Vector3(b * 0.9, b * 0.2, b * 0.9), Vector3(0, b * 0.35, 0), _mat("dark"))
			for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				_box(root, Vector3(0.12, b * 0.75, 0.12), Vector3(s.x * b * 0.35, -0.1, s.y * b * 0.35), _mat("dark"))
				_box(root, Vector3(0.5, 0.08, 0.5), Vector3(s.x * b * 0.35, -b * 0.45, s.y * b * 0.35), _mat("trim"))
	return root


## A basis whose -y points along `axis` (a nozzle's way out).
static func _towards(axis: Vector3i) -> Basis:
	var down := Vector3(axis)
	var up := -down
	var side := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := side.cross(up).normalized()
	var z := x.cross(up).normalized()
	return Basis(x, up, z)


static func _box(parent: Node3D, size: Vector3, at: Vector3, m: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	_mesh(parent, box, at, m)


static func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	parent.add_child(mi)


static func _mat(name: String) -> Material:
	if _mats.has(name):
		return _mats[name]
	# Hull plating: the shared plated shader, panels half a block wide.
	var plated := {"hull": [Color(0.72, 0.73, 0.75), 0.4, 0.45], "dark": [Color(0.2, 0.21, 0.24), 0.6, 0.4], "cargo": [Color(0.55, 0.5, 0.35), 0.2, 0.65]}
	if plated.has(name):
		_mats[name] = Hull.material(plated[name][0], Ship.BLOCK * 0.5, plated[name][1], plated[name][2], 0.25)
		return _mats[name]
	var m := StandardMaterial3D.new()
	match name:
		"hull":
			m.albedo_color = Color(0.72, 0.73, 0.75)
			m.roughness = 0.45
			m.metallic = 0.4
		"seam":
			m.albedo_color = Color(0.3, 0.31, 0.34)
		"trim":
			m.albedo_color = Color(0.95, 0.55, 0.15)
		"dark":
			m.albedo_color = Color(0.18, 0.19, 0.22)
			m.metallic = 0.6
			m.roughness = 0.4
		"cargo":
			m.albedo_color = Color(0.55, 0.5, 0.35)
			m.roughness = 0.7
		"tyre":
			m.albedo_color = Color(0.08, 0.08, 0.09)
			m.roughness = 0.95
		"glass":
			m.albedo_color = Color(0.25, 0.55, 0.7, 0.55)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.05
			m.metallic = 0.3
		"ion":
			m.albedo_color = Color(0.2, 0.25, 0.35)
			m.emission_enabled = true
			m.emission = Color(0.3, 0.6, 1.0)
			m.emission_energy_multiplier = 0.6
		"glow":
			m.albedo_color = Color(0.3, 1.0, 0.8)
			m.emission_enabled = true
			m.emission = Color(0.3, 1.0, 0.8)
			m.emission_energy_multiplier = 2.0
		_:
			# Flames: blue for ion, orange for the others.
			var c := Color(0.4, 0.7, 1.0) if name == "flame_ion_thruster" else Color(1.0, 0.55, 0.2)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(c.r, c.g, c.b, 0.6)
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mats[name] = m
	return m
