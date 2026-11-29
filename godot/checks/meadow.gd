## A meadow in the real game: at the Flowers stage flower clumps grow in the grass around you, and at
## night, from the Insects stage, the insects glow as fireflies.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var veg: Vegetation = main.get("vegetation")
	var fauna: Fauna = main.get("fauna")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	main.set("planet", {"heat": 2000000.0, "pressure": 2000000.0, "oxygen": 1500000.0, "biomass": 1500000.0})
	(main.get("sky") as SkyCycle).time = SkyCycle.DAY_SECONDS * 0.95
	await tree.create_timer(6.0).timeout
	var flowers := 0
	var meshes: Array = veg.get("_flower_meshes")
	for mm: MultiMeshInstance3D in veg.find_children("*", "MultiMeshInstance3D", true, false):
		if meshes.has(mm.multimesh.mesh):
			flowers += mm.multimesh.instance_count
	if flowers < 50:
		return "only %d flowers around you at the Insects stage" % flowers
	if fauna.night < 0.8 or float(fauna.get("_insect_glow").emission_energy_multiplier) < 4.0:
		return "no fireflies at night (night %s)" % fauna.night
	return ""
