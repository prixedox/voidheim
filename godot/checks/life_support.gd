## Life support in the real game: a base that outgrows the pod's reactor loses its rooms' air at night
## with no batteries, on a clock the HUD shows; standing inside, the air goes when the rooms' air does.
## A meteor knocks a machine offline, which here eases the load; E beside it repairs it.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var sky: SkyCycle = main.get("sky")
	var hud: Hud = main.get("hud")
	var base: Base = main.get("base")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	main.call("_pose_for_shot", "base")
	# Two relays outside push life support past the pod's reactor.
	var gen_key := ""
	for key: String in base.pieces:
		if base.pieces[key].kind == "o2_generator":
			gen_key = key
	var c := VoidBuild._cell_from(gen_key)
	var relays: Array[String] = []
	for dx: int in [5, 6]:
		var k := "device:%d:%d" % [c.x + dx, c.y]
		base.place(k, "o2_relay", float(main.call("_cell_ground", k)))
		relays.append(k)
	sky.time = SkyCycle.DAY_SECONDS * 2.0
	await tree.create_timer(0.5).timeout
	if main.get("life_share") >= 1.0:
		return "life support for %s kW at midnight with no grid is fully powered" % LifeSupport.demand(base.count_of(LifeSupport.POWER))
	if not hud.room_air_shown():
		return "no base-air countdown while life support is short"
	var air: float = main.get("room_air")
	if air >= LifeSupport.ROOM_AIR:
		return "the rooms' air didn't fall"
	# Inside the room, the air goes with the rooms'.
	var centre := VoidBuild.cell_centre(c)
	player.global_position = Vector3(centre.x + 1.2, float(base.pieces[gen_key].y) + 0.3, centre.y)
	await tree.process_frame
	await tree.process_frame
	if not player.breathable:
		return "the room isn't breathable before its air runs out: base %s, air %s, rooms %s, at %s, gen %s" % [base.breathable(player.global_position), main.get("room_air"), base.rooms, VoidBuild.cell_of(player.global_position), c]
	main.set("room_air", 0.1)
	await tree.create_timer(1.2).timeout
	if player.breathable:
		return "the room still breathes with its air run out"
	# A meteor knocks out both relays: the load falls back under the pod's reactor and the air returns.
	for k in relays:
		main.call("do_op", {"op": "knock", "key": k})
	await tree.create_timer(0.5).timeout
	if not base.is_offline(relays[0]) or main.get("life_share") < 1.0:
		return "knocked-out relays still draw power (share %s)" % main.get("life_share")
	if hud.room_air_shown() or float(main.get("room_air")) <= 0.1:
		return "power back, the rooms' air didn't come back (%s)" % main.get("room_air")
	if not player.breathable:
		return "the room didn't breathe again"
	# Repair one by hand.
	player.inventory = {"plate": 2, "wire": 4}
	var rc := VoidBuild.cell_centre(VoidBuild._cell_from(relays[0]))
	player.global_position = Vector3(rc.x + 1.0, float(base.pieces[relays[0]].y) + 0.3, rc.y)
	main.call("interact")
	if base.is_offline(relays[0]) or Inventory.count(player.inventory, "plate") != 1:
		return "E beside the relay didn't repair it: offline %s, pack %s" % [base.is_offline(relays[0]), player.inventory]
	return ""
