## Heavy swing in the real game: hold the strike until it winds up, let go, and one blow staggers a
## stalker that light blows barely dent.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	player.global_position = Vector3(60, gen.height(60.0, 0.0) + 0.3, 0)
	await tree.create_timer(0.5).timeout
	player.inventory = {"hand_drill": 1, "iron_blade": 1}
	player.view_yaw = 0.0
	var stalker: Creature = main.call("spawn_creature", "stalker", player.global_position + Vector3(0, 0, -2.4))
	stalker.process_mode = Node.PROCESS_MODE_DISABLED
	await tree.physics_frame
	stalker.process_mode = Node.PROCESS_MODE_INHERIT
	var full := stalker.hp
	main.call("_on_swung", player.camera.global_position, -player.camera.global_basis.z, false)
	var light := full - stalker.hp
	if stalker.state == Creature.State.STAGGER:
		return "one light blow staggered a stalker"
	if light <= 0.0 or light >= float(Gear.DEFS.iron_blade.damage):
		return "the stalker's plates didn't blunt a light blow: it took %.1f" % light
	await tree.create_timer(0.8).timeout
	player.vitals.stamina = 100.0
	var got := [false]
	player.charged.connect(func() -> void: got[0] = true, CONNECT_ONE_SHOT)
	player.set("_charging", 0.0)
	await tree.create_timer(VoidCombat.HEAVY_HOLD + 0.15).timeout
	if not got[0] or not player.charged_up():
		return "holding the strike didn't wind it up"
	stalker.global_position = player.global_position + Vector3(0, 0, -2.4)
	var before := stalker.hp
	var stamina := player.vitals.stamina
	player.call("_try_heavy")
	player.set("_charging", -1.0)
	if not is_equal_approx(stamina - player.vitals.stamina, VoidCombat.HEAVY_STAMINA):
		return "a heavy swing cost %.1f stamina" % (stamina - player.vitals.stamina)
	# The chop lands at its clip's contact, well inside half a second.
	await tree.create_timer(0.5, true, false, true).timeout
	var heavy := before - stalker.hp
	if heavy <= light * VoidCombat.HEAVY_DAMAGE:
		return "a heavy blow took %.1f where a light one took %.1f" % [heavy, light]
	if stalker.state != Creature.State.STAGGER:
		return "a heavy blow didn't stagger the stalker (state %s)" % stalker.state
	return ""
