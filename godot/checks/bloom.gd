## The colour bloom in the real game (v13 W2): a relay placed by day, powered by the pod, sends its colour
## out from nothing to its full reach over a second or two, with a chord.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var sky: SkyCycle = main.get("sky")
	var base: Base = main.get("base")
	var audio: Audio = main.get("audio")
	var fx: BreathFx = main.get("breath_fx")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	sky.time = SkyCycle.DAY_SECONDS * 0.5
	await tree.create_timer(2.5).timeout
	var c := VoidBuild.cell_of(player.global_position + Vector3(10, 0, 0))
	var key := "device:%d:%d" % [c.x, c.y]
	var before := int(audio.heard.get("bloom", 0))
	base.place(key, "o2_relay", float(main.call("_cell_ground", key)))
	var at := VoidBuild.cell_centre(c)
	await tree.create_timer(0.3).timeout
	if float(main.get("life_share")) < 1.0:
		return "a relay by day isn't powered by the pod (life support %.2f)" % float(main.get("life_share"))
	var early := _reach(fx, at)
	await tree.create_timer(Breath.BLOOM_SECONDS + 0.5).timeout
	var late := _reach(fx, at)
	if int(audio.heard.get("bloom", 0)) <= before:
		return "no chord as the relay came alive"
	if early < 0.0 or late < 0.0:
		return "the relay at %s isn't among the colour spots" % at
	if not (early < Breath.SPOT_RADIUS * 0.9 and is_equal_approx(late, Breath.SPOT_RADIUS)):
		return "the colour didn't bloom out: %.1f m just after, %.1f m later" % [early, late]
	return ""


## The colour's reach the shader has for the spot at `at` (-1 if none).
func _reach(fx: BreathFx, at: Vector2) -> float:
	var m := fx.material_override as ShaderMaterial
	for s: Vector4 in m.get_shader_parameter("spots"):
		if Vector2(s.x, s.y).distance_to(at) < 1.0:
			return s.z
	return -1.0
