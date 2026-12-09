## v14 X4: on a frost world snow lies on the tops of what you build, not only on the ground: a base piece
## put up there wears the snow overlay (Snowfall), keeps it after its build glow, and the overlay's cover
## follows VoidWeather.settled_snow. A ship's blocks wear it too, and get it back when their scorch is
## mended. On Outhold nothing wears it.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	for i in 10:
		await tree.process_frame
	var base: Base = main.get("base")
	var gen: TerrainGen = main.get("terrain_gen")
	base.place("cell:30:30", "floor", gen.height(61, 61) + 0.1)
	if _snowy(base, "cell:30:30"):
		return "a floor on Outhold wears snow"
	# As Main sets it up on Rime.
	var fx: WeatherFx = main.get("weather_fx")
	fx.kind = "blizzard"
	Snowfall.on = true
	base.place("cell:31:30", "floor", gen.height(63, 61) + 0.1)
	if not _snowy(base, "cell:31:30"):
		return "a floor on a frost world wears no snow"
	base.place("roof:31:30", "roof", gen.height(63, 61) + 0.1)
	if not _snowy(base, "roof:31:30"):
		return "a roof on a frost world wears no snow"
	await (base.rise("cell:31:30") as Tween).finished
	if not _snowy(base, "cell:31:30"):
		return "the build glow took the snow off a floor"
	for i in 3:
		await tree.process_frame
	var cover := float(Snowfall.material().get_shader_parameter("cover"))
	if cover < VoidWeather.settled_snow("blizzard", 0.0) - 0.001:
		return "the snow on builds is %s thick, under the least a frost world has" % cover
	var sb := ShipBody.new()
	sb.position = Vector3(70, gen.height(70, 40) + 2.0, 40)
	sb.ship.add(Vector3i.ZERO, "cockpit", 4)
	sb.ship.add(Vector3i(1, 0, 0), "armor", 4)
	main.call("_add_ship", sb)
	await tree.physics_frame
	var look: Node = (sb.get("_looks") as Dictionary)[Vector3i(1, 0, 0)]
	if not _wears(look, Snowfall.material()):
		return "a ship's block on a frost world wears no snow"
	(sb.get("wear") as Dictionary)[Vector3i(1, 0, 0)] = 0.0
	sb.call("_show_wear", Vector3i(1, 0, 0))
	if not _wears(look, Snowfall.material()):
		return "a mended ship block lost its snow"
	Snowfall.on = false
	fx.kind = "dust"
	return ""


func _snowy(base: Base, key: String) -> bool:
	return _wears(base.get("_nodes")[key], Snowfall.material())


func _wears(node: Node, overlay: Material) -> bool:
	return node.find_children("*", "MeshInstance3D", true, false).any(func(m: MeshInstance3D) -> bool: return m.material_overlay == overlay)
