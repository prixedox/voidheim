## The game's particle puffs face the camera at their own scale (v14 U1): a running emitter's particles not
## yet emitted drew as one soft black ball at the emitter under BILLBOARD_PARTICLES (the jet, a pod's
## re-entry, a plume, a smoke trail). Starts each effect in the real game and looks at every CPU emitter's
## quad under main.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	for i in 60:
		await tree.process_frame
	var at := Vector3(0, 2, -6)
	Effects.dust(main, at, Color.WHITE, 1.0)
	Effects.mist(main, at, Color.WHITE, 1.0)
	Effects.motes(main, at, Color.WHITE, 6)
	for p: Node3D in [Effects.plume(Color.WHITE, 1.5, 8), Effects.trail(), Effects.reentry()]:
		main.add_child(p)
	await tree.process_frame
	var seen := 0
	for n: Node in main.find_children("*", "CPUParticles3D", true, false):
		var mat := ((n as CPUParticles3D).mesh.surface_get_material(0) if (n as CPUParticles3D).mesh else null) as BaseMaterial3D
		if mat == null or mat.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED:
			continue
		seen += 1
		if mat.billboard_mode == BaseMaterial3D.BILLBOARD_PARTICLES or not mat.billboard_keep_scale:
			return "%s faces the camera as particles: its unborn puffs draw as a black ball" % n.get_path()
	if seen < 5:
		return "only %d puff emitters found" % seen
	return ""
