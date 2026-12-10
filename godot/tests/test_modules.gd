extends TestCase


## Each module eases only its own danger, draws air, and comes out when it leaves the pack.
func test_modules() -> void:
	check(Modules.chill("", "HEAT") == 1.0 and Modules.air("") == 1.0, "no module changed something")
	check(Modules.chill("heater_coil", "HEAT") == 0.5 and Modules.chill("heater_coil", "COOL") == 0.5, "heater coil doesn't ease heat or cold")
	check(Modules.chill("heater_coil", "FILTER") == 1.0, "heater coil clears spores")
	check(Modules.chill("spore_filter", "FILTER") < 1.0 and Modules.chill("spore_filter", "HEAT") == 1.0, "spore filter eases the wrong gauge")
	check(Modules.air("heater_coil") > 1.0, "heater coil draws no air")
	check(Modules.air("air_recycler") < 1.0, "recycler saves no air")
	check(Modules.jets("jump_jet") and not Modules.jets("heater_coil"), "jet wrong")
	check(Modules.fitted("jump_jet", {}) == "" and Modules.fitted("jump_jet", {"jump_jet": 1}) == "jump_jet", "fitted wrong")
	check(Modules.valid("") and Modules.valid("spore_filter") and not Modules.valid("nope") and not Modules.valid(3), "valid wrong")
	for id: String in Modules.DEFS:
		check(Items.exists(id) and Recipes.DEFS.has(id), "%s can't be made" % id)
	var v := Vitals.new()
	var plain := v.drain(false)
	v.module_scale = Modules.air("air_recycler")
	check(v.drain(false) < plain, "recycler didn't slow the drain")
	check(Cold.BODY.values().all(func(r: Dictionary) -> bool: return Modules.DEFS.values().any(
		func(m: Dictionary) -> bool: return (m.get("gauges", []) as Array).has(r.gauge))), "a gauge no module eases")


func test_the_jump_jet_burns_as_a_thruster_flame() -> void:
	# v14 S6: blended puffs drew as a black ball at the pack; the flame is now a thruster's cut-out tongue.
	var p := Effects.flame()
	var cone := p.get_node_or_null("Cone") as MeshInstance3D
	check(cone != null, "the jet's flame has no cone")
	if cone != null:
		var mat := cone.mesh.surface_get_material(0) as ShaderMaterial
		check(mat != null and mat.shader == preload("res://game/ships/flame.gdshader"), "the jet doesn't burn with the thruster's flame")
		check(mat != null and is_equal_approx(float(mat.get_shader_parameter("reach")), 2.0), "the cone's flame doesn't reach its tip")
	check(not p.visible, "an unlit jet flame shows")
	Effects.burn(p, true)
	check(p.visible and (p.get_node("Glow") as OmniLight3D).visible, "a lit jet flame doesn't show")
	Effects.burn(p, false)
	check(not p.visible, "a jet flame put out still shows")
	p.free()


func test_puffs_face_the_camera_at_their_own_scale() -> void:
	# v14 U1: under BILLBOARD_PARTICLES a running emitter's unborn puffs drew as a black ball at the emitter.
	for p: CPUParticles3D in [Effects.plume(Color.WHITE, 1.0, 4), Effects.trail(), Effects.reentry().get_node("Smoke")]:
		var mat := p.mesh.surface_get_material(0) as BaseMaterial3D
		check(mat.billboard_mode == BaseMaterial3D.BILLBOARD_ENABLED and mat.billboard_keep_scale, "%s's puffs face the camera as particles" % p.name)
		(p.get_parent() if p.get_parent() else p).free()


func test_a_flash_is_laid_over_the_view() -> void:
	# v14 U2: added to sunlit sand, a blow's flash hardly showed by day.
	check(Effects._flash_material(Color.ORANGE).blend_mode == BaseMaterial3D.BLEND_MODE_MIX, "the flash is added, not laid over")
