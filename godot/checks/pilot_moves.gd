## The pilot's tool fighting, in the real game: quick light swings chain swing, back-swing and chop, then
## start over after a pause; a held strike draws the tool up overhead and lets it drop without a chop when
## cancelled; a raised guard holds the tool across the chest; a parry snaps it out; a beaten guard and a
## meteor's blast stagger the pilot.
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
	player.vitals.health = 1e6
	# v14 G1: awake on the new spot first. Main holds the pilot still until the ground under it can be stood
	# on, and a pilot held still neither counts down its swing nor plays its strike out: on a busy machine
	# the swings after the first were refused ("three quick swings played steps [0, 0, 0]").
	var awake := 0
	for i in 1200:
		await tree.process_frame
		awake = awake + 1 if player.process_mode != Node.PROCESS_MODE_DISABLED else 0
		if awake >= 10:
			break
	await tree.create_timer(0.5).timeout
	var body: BodyMesh = player.rig.get("_body")
	var steps: Array[int] = []
	for i in 3:
		player.vitals.stamina = 100.0
		player.call("_try_swing")
		steps.append(int(player.get("_combo_step")))
		if not body.is_striking():
			return "swing %d played no strike" % i
		await tree.create_timer(VoidCombat.COMBO_COOLDOWN[i] + 0.05).timeout
	if steps != [0, 1, 2]:
		return "three quick swings played steps %s%s" % [steps, " (the pilot held still)" if player.process_mode == Node.PROCESS_MODE_DISABLED else ""]
	await tree.create_timer(VoidCombat.COMBO_GAP + 0.2).timeout
	player.call("_try_swing")
	if int(player.get("_combo_step")) != 0:
		return "a swing after a pause played step %d" % player.get("_combo_step")
	await tree.create_timer(1.0).timeout
	player.rig.charge()
	if not body.is_holding_heavy():
		return "winding up didn't hold the tool overhead"
	player.rig.release_charge()
	if body.is_holding_heavy() or body.is_striking():
		return "letting a wind-up go still held or struck"
	player.set("_guard_up", 1.0)
	await tree.physics_frame
	await tree.process_frame
	await tree.process_frame
	if not body.is_guarding():
		return "a raised guard doesn't hold the tool across the chest"
	player.set("_guard_up", 0.05)
	player.vitals.stamina = 100.0
	if player.receive_hit(10.0, player.global_position + Vector3(0, 1, -2)) != VoidCombat.Outcome.PARRIED:
		return "a fresh guard didn't parry"
	if body.get("_clip") != BodyClips.DEFLECT:
		return "a parry didn't snap the guard out"
	player.set("_guard_up", 1.0)
	player.vitals.stamina = 0.0
	if player.receive_hit(30.0, player.global_position + Vector3(0, 1, -2)) != VoidCombat.Outcome.GUARD_BREAK:
		return "a guard with no stamina wasn't broken"
	if not body.is_staggered():
		return "a broken guard didn't stagger the pilot"
	player.set("_guard_up", -1.0)
	await tree.create_timer(1.2).timeout
	if body.is_staggered():
		return "the stagger never ended"
	player.take_impact(20.0)
	if not body.is_staggered():
		return "a meteor's blast didn't stagger the pilot"
	return ""
