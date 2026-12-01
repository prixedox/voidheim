## How each ship block looks, modelled in Blender: armour panels, a cockpit with a canopy, thrusters
## with a bell nozzle and a flame that shows when firing, a gimballed gyro, a battery, cargo, landing legs,
## a drill whose bit spins, a refinery with a glowing furnace, oxygen bottles and a turret that aims.
class_name ShipLook
extends RefCounted

static var _mats := {}


static func block(kind: String, dir: int) -> Node3D:
	var root := Node3D.new()
	var b := Ship.BLOCK
	match kind:
		"ion_thruster", "atmo_thruster", "hydrogen_thruster", "plasma_thruster":
			var pivot := Node3D.new()
			pivot.basis = _towards(Ship.AXES[dir])
			root.add_child(pivot)
			pivot.add_child(_model({"ion_thruster": "thruster_ion", "plasma_thruster": "thruster_plasma"}.get(kind, "thruster")))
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
			# v12: the burn lights the ground and hull round the nozzle; ShipBody sets its energy by throttle.
			var glow := OmniLight3D.new()
			glow.name = "Glow"
			glow.light_color = FLAME_TINTS.get(kind, Color(1.0, 0.55, 0.2))
			glow.light_energy = 0.0
			glow.omni_range = b * 4.0
			glow.position = Vector3(0, -b * 0.9, 0)
			holder.add_child(glow)
		"armor_slope":
			# The slope faces the block's `dir`, built facing -y like a nozzle.
			var pivot := Node3D.new()
			pivot.basis = _towards(Ship.AXES[dir])
			root.add_child(pivot)
			pivot.add_child(_model(kind))
		"ship_drill":
			# The bit points along `dir`, in a holder ShipBody finds by name and spins.
			var pivot := Node3D.new()
			pivot.basis = _towards(Ship.AXES[dir])
			root.add_child(pivot)
			pivot.add_child(_model(kind))
			var bit := Node3D.new()
			bit.name = "Bit"
			pivot.add_child(bit)
			bit.add_child(_model("ship_drill_bit"))
		"turret":
			root.add_child(_model(kind))
			# The head turns on its own, named so ShipBody finds it and the world aims it.
			var head := Node3D.new()
			head.name = "Head"
			root.add_child(head)
			head.add_child(_model("turret_head"))
		"cockpit":
			root.add_child(_model(kind))
			# v12: the cabin's console glows on the pilot's face; ShipBody brightens it while flown.
			var cabin := OmniLight3D.new()
			cabin.name = "Cabin"
			cabin.light_color = Color(0.35, 0.85, 1.0)
			cabin.light_energy = 0.25
			cabin.omni_range = b * 0.9
			cabin.position = Vector3(0, b * 0.3, -b * 0.2)
			root.add_child(cabin)
		"connector":
			root.add_child(_model(kind))
			# v12: the collar rings turn in their own holder while the connector reaches for a partner.
			var rings := Node3D.new()
			rings.name = "Rings"
			root.add_child(rings)
			rings.add_child(_model("connector_rings"))
		"landing_gear":
			root.add_child(_model(kind))
			# v12: the legs fold up into the plate in flight, from a hinge at the plate's underside.
			var legs := Node3D.new()
			legs.name = "Legs"
			legs.position = Vector3(0, b * LEG_HINGE, 0)
			root.add_child(legs)
			var leg_mesh := _model("landing_gear_legs")
			leg_mesh.position = Vector3(0, -b * LEG_HINGE, 0)
			legs.add_child(leg_mesh)
		"light":
			root.add_child(_model(kind))
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.92, 0.8)
			lamp.light_energy = 2.0
			lamp.omni_range = 14.0
			root.add_child(lamp)
		_:
			root.add_child(_model(kind))
	return root


## v12: the light a burning thruster casts, by kind.
const FLAME_TINTS := {"ion_thruster": Color(0.4, 0.7, 1.0), "plasma_thruster": Color(0.8, 0.45, 1.0)}
## Where a landing gear's legs hinge, in blocks above its centre (the plate's underside).
const LEG_HINGE := 0.25


## v12, nav lights: a small glowing lens and its light, red to port, green to starboard, white strobes.
static func nav_light(color: Color) -> MeshInstance3D:
	var lens := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.09
	s.height = 0.18
	s.radial_segments = 8
	s.rings = 4
	lens.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	lens.material_override = m
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamp := OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.light_color = color
	lamp.light_energy = 0.8
	lamp.omni_range = 4.0
	lens.add_child(lamp)
	return lens


## The block meshes from art/ships.glb (tools/blender/ships.py), loaded once.
static var _meshes := {}


## An instance of block mesh `mesh_name`, each material slot painted with the matching ship material.
static func _model(mesh_name: String) -> MeshInstance3D:
	if _meshes.is_empty():
		var scene := (preload("res://art/ships.glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(mi.name)] = mi.mesh
		scene.free()
	assert(_meshes.has(mesh_name), "ships.glb has no block %s (has %s)" % [mesh_name, _meshes.keys()])
	var m := MeshInstance3D.new()
	m.mesh = _meshes[mesh_name]
	for i in m.mesh.get_surface_count():
		m.set_surface_override_material(i, _mat(m.mesh.surface_get_material(i).resource_name.to_lower()))
	return m


## A basis whose -y points along `axis` (a nozzle's way out).
static func _towards(axis: Vector3i) -> Basis:
	var down := Vector3(axis)
	var up := -down
	var side := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := side.cross(up).normalized()
	var z := x.cross(up).normalized()
	return Basis(x, up, z)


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
		"furnace":
			m.albedo_color = Color(1.0, 0.45, 0.1)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.4, 0.08)
			m.emission_energy_multiplier = 2.5
		"lamp":
			var lamp := ShaderMaterial.new()
			lamp.shader = preload("res://game/ships/lamp.gdshader")
			_mats[name] = lamp
			return lamp
		"screen":
			var screen := ShaderMaterial.new()
			screen.shader = preload("res://game/ships/screen.gdshader")
			screen.set_shader_parameter("power", 0.7)
			_mats[name] = screen
			return screen
		"glow":
			m.albedo_color = Color(0.3, 1.0, 0.8)
			m.emission_enabled = true
			m.emission = Color(0.3, 1.0, 0.8)
			m.emission_energy_multiplier = 2.0
		_:
			# Flames: blue for ion, violet for plasma, orange for the others.
			var flame := ShaderMaterial.new()
			flame.shader = preload("res://game/ships/flame.gdshader")
			flame.set_shader_parameter("tint", {"flame_ion_thruster": Color(0.4, 0.7, 1.0), "flame_plasma_thruster": Color(0.8, 0.45, 1.0)}.get(name, Color(1.0, 0.55, 0.2)))
			_mats[name] = flame
			return flame
	_mats[name] = m
	return m
