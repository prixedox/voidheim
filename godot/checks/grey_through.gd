## v14 W5: the water and the doorways' air shimmer read the screen copied before the grey and paint over
## it, so they grey themselves by the same air as the grey: BreathFx tells them where the air is alike.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	for i in 10:
		await tree.process_frame
	var fx: BreathFx = main.get("breath_fx")
	var grey := fx.material_override as ShaderMaterial
	var water := (main.get("water") as MeshInstance3D).material_override as ShaderMaterial
	for pair: Array in [["the water", water], ["the doorways' shimmer", Base.shimmer_material()]]:
		var m: ShaderMaterial = pair[1]
		if not m.shader.code.contains("air.gdshaderinc"):
			return "%s doesn't grey by the air (its shader has no air.gdshaderinc)" % pair[0]
		for p: String in ["spot_count", "suit", "suit_radius", "world"]:
			if m.get_shader_parameter(p) != grey.get_shader_parameter(p):
				return "%s isn't told the air the grey is: %s %s, the grey's %s" % [pair[0], p, m.get_shader_parameter(p), grey.get_shader_parameter(p)]
		if m.get_shader_parameter("spots") != grey.get_shader_parameter("spots"):
			return "%s doesn't have the grey's air spots" % pair[0]
	return ""
