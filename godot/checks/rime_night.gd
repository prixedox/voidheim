## Rime's long night in the real game: the sun stays down, the suit lamp (T) lights the ground 15 m ahead
## and costs air, and a powered floodlight lights the ground all round it out to its reach, but not
## unpowered and not beyond. Light is sampled at points on the ground against each light's cone and range.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	var sky: SkyCycle = main.get("sky")
	var save: SaveData = main.get("save")
	var base: Base = main.get("base")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	save.body = "rime"
	sky.set_body("rime")
	# A little after the dead moon's dusk Rime is already dark.
	sky.time = SkyCycle.DAY_SECONDS * 2.72
	await tree.create_timer(0.3).timeout
	if sky.daylight() > 0.0 or SkyCycle.daylight_at(sky.time, "outhold") <= 0.0:
		return "Rime's night didn't come before the dead moon's (Rime %.2f, dead moon %.2f)" % [sky.daylight(), SkyCycle.daylight_at(sky.time, "outhold")]
	var spot := Vector3(80, gen.height(80.0, 0.0) + 0.3, 0)
	player.global_position = spot
	await tree.create_timer(0.5).timeout
	var press := InputEventAction.new()
	press.action = &"lamp"
	press.pressed = true
	Input.parse_input_event(press)
	await tree.create_timer(0.3).timeout
	if not player.lamp_on() or not player.vitals.lamp:
		return "T didn't light the suit lamp (lit %s, drawing air %s)" % [player.lamp_on(), player.vitals.lamp]
	var ahead: Vector3 = player.rig.global_basis.z.normalized()
	var far := spot + ahead * 15.0
	far.y = gen.height(far.x, far.z)
	if not _lights(player.rig.lamp, far):
		return "the suit lamp doesn't reach the ground 15 m ahead"
	var behind := spot - ahead * 5.0
	behind.y = gen.height(behind.x, behind.z)
	if _lights(player.rig.lamp, behind):
		return "the suit lamp lights the ground behind you"
	# A floodlight with no power stays dark; with a charged battery it lights its circle.
	var at := spot + Vector3(30, 0, 0)
	var key := VoidBuild.key_at("floodlight", at)
	main.call("do_op", {"op": "place", "key": key, "kind": "floodlight", "y": gen.height(at.x, at.z), "extra": {}})
	main.set("_compass_left", 0.0)
	main.set("battery_charge", 0.0)
	await tree.create_timer(0.5).timeout
	var flood := ((base.get("_nodes") as Dictionary)[key] as Node).get_node("Flood") as SpotLight3D
	var centre := VoidBuild.cell_centre(VoidBuild._cell_from(key))
	var mast := Vector3(centre.x, gen.height(centre.x, centre.y), centre.y)
	if _lights(flood, mast + Vector3(4, 0, 0)):
		return "an unpowered floodlight lights the ground"
	var cell := VoidBuild._cell_from(key) + Vector2i(3, 0)
	var bat := "fac:%d:%d" % [cell.x, cell.y]
	base.place(bat, "battery", base.level_for(bat, main.call("_cell_ground", bat)), {"dir": 0})
	await tree.create_timer(0.3).timeout
	main.set("battery_charge", Factory.BATTERY_KJ)
	await tree.create_timer(0.5).timeout
	for r: float in [0.0, 6.0, VoidBuild.FLOODLIGHT_REACH - 0.5]:
		for a: float in [0.0, 2.1, 4.2]:
			var p := mast + Vector3(cos(a), 0, sin(a)) * r
			p.y = gen.height(p.x, p.z)
			if not _lights(flood, p):
				return "a powered floodlight leaves the ground %.1f m out dark (energy %.1f, power %.2f)" % [r, flood.light_energy, main.get("power_share")]
	var out := mast + Vector3(VoidBuild.FLOODLIGHT_REACH + 6.0, 0, 0)
	out.y = gen.height(out.x, out.z)
	if _lights(flood, out):
		return "the floodlight lights the ground %.0f m out, past its reach" % (VoidBuild.FLOODLIGHT_REACH + 6.0)
	var lamp_off := InputEventAction.new()
	lamp_off.action = &"lamp"
	lamp_off.pressed = true
	Input.parse_input_event(lamp_off)
	await tree.create_timer(0.3).timeout
	if player.lamp_on() or player.vitals.lamp:
		return "T again didn't put the suit lamp out"
	return ""


## Whether `light` shines on point `p`: lit, within range and inside its cone.
func _lights(light: SpotLight3D, p: Vector3) -> bool:
	if not light.is_visible_in_tree() or light.light_energy <= 0.0:
		return false
	var to := p - light.global_position
	if to.length() > light.spot_range:
		return false
	var axis := -light.global_basis.z.normalized()
	return rad_to_deg(axis.angle_to(to.normalized())) <= light.spot_angle
