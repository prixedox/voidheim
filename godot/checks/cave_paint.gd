## The ore veins and crystals in every cave in the world are lit, not flat (v14 S5): each Vein and Crystal
## surface of the placed cave models wears the game's paint (FeatureField.paint), not the glb's own glowing
## material, which in a cave's dark showed as flat orange and pale cut-outs on the walls (cave_c).
extends RefCounted


func run(main: Node) -> String:
	var field: FeatureField = main.get("feature_field")
	var seen := {}
	for mi: MeshInstance3D in field.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var slot := mi.mesh.surface_get_material(s).resource_name
			if not slot in ["Vein", "Crystal"]:
				continue
			seen[slot] = true
			var look := mi.get_surface_override_material(s)
			if look != FeatureField.paint(slot):
				return "a %s surface of a placed %s wears %s, not the game's paint" % [slot, mi.mesh.resource_name, look]
	for slot: String in ["Vein", "Crystal"]:
		if not seen.has(slot):
			return "no %s surface among the placed features" % slot
	return ""
