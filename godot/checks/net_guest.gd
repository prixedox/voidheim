## Co-op, guest side (run with --join=127.0.0.1): the host's world arrives (with the floor the host
## placed); the host is drawn as a pilot; the host's planet values arrive; a floor I build goes through
## the host and back; plate fetched from the host's chest comes into my pack, and stored goes back.
## The host's copy carries its shield and wears its suit; the host's milestone and Beacon progress
## replace mine; the cockpit the host wears shows worn here, and I weld it. The host gives me my player
## key against a token I keep for it; my dropped pack goes through the host, its thief robs it, and I
## pick up what the thief dropped. A floor the host refuses (its spot taken) costs me nothing; one it takes
## costs me when it comes back. I leave and rejoin: my token gets me the same key, and I tell the host my
## pack again.
extends RefCounted

## Steps of 0.05 s to wait for the host to show something (30 s): on a loaded machine the host's player
## stays frozen until its ground is built, and only then straps its shield and wears its suit (v14 W1).
const WAIT := 600


func run(main: Node) -> String:
	var tree := main.get_tree()
	for i in 1200:
		await tree.create_timer(0.05).timeout
		if Net.joined:
			break
	if not Net.joined:
		return "never received the host's world"
	# The world reloads as the host's; wait for it.
	for i in 200:
		await tree.process_frame
	var world := tree.current_scene
	var base: Base = world.get("base")
	if not base.pieces.has("cell:9:9"):
		return "the host's floor isn't in the world I got (pieces %s)" % [base.pieces.keys()]
	var drawn := false
	for i in 200:
		await tree.create_timer(0.05).timeout
		if (world.get("_puppets") as Dictionary).size() == 1:
			drawn = true
			break
	if not drawn:
		return "the host isn't drawn (others %s)" % [Net.others]
	var host_rig: PilotRig = (world.get("_puppets") as Dictionary).values()[0]
	# v14 N2: the host's name over its head and its colour on its stripes, as the roster has them.
	var want := Lobby.tag(Net.roster.get(1, {}), 1)
	for i in WAIT:
		if host_rig.tag != null:
			break
		await tree.create_timer(0.05).timeout
	if host_rig.tag == null or host_rig.tag.text != want.name or not host_rig.tag.is_visible_in_tree():
		return "the host's name isn't over its head (tag %s, roster %s)" % [host_rig.tag.text if host_rig.tag else "none", Net.roster]
	if host_rig.stripe() != PilotLook.stripe_of(want.color) or host_rig.tag.modulate != PilotLook.stripe_of(want.color):
		return "the host's copy isn't in its colour (stripes %s, name %s, roster's %s)" % [host_rig.stripe(), host_rig.tag.modulate, want.color]
	print("guest: the host shows as '%s' in %s" % [want.name, want.color])
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		if host_rig.shield_shown() == "iron_shield":
			break
	if host_rig.shield_shown() != "iron_shield":
		return "the host's shield isn't on its copy here (strapped %s)" % [host_rig.shield_shown()]
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		if host_rig.suit_shown() == "cobalt_suit":
			break
	if host_rig.suit_shown() != "cobalt_suit":
		return "the host's suit isn't on its copy here (wearing %s)" % [host_rig.suit_shown()]
	# My own count of the game's progress goes; the host's comes in with its next world tick.
	var save: SaveData = world.get("save")
	save.milestone = 0
	save.milestone_paid = {}
	save.beacon = 0
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		if save.milestone == 2 and save.beacon == 1:
			break
	if save.milestone != 2 or save.milestone_paid != {"circuit": 5} or save.beacon != 1 or save.beacon_paid != {"rod": 7}:
		return "the host's progress didn't reach me: milestone %d %s, beacon %d %s" % [save.milestone, save.milestone_paid, save.beacon, save.beacon_paid]
	# Dodge, then walk a few strides: the host's copy of me must boost and print the ground.
	var walker: VoidPlayer = world.get("player")
	# The ground under a joining guest took 6.1 s to build on 2026-11-24; allow a slow machine plenty.
	for i in 400:
		await tree.create_timer(0.05).timeout
		if walker.process_mode != Node.PROCESS_MODE_DISABLED and walker.is_on_floor():
			break
	if not walker.try_dodge():
		return "couldn't dodge for the host to see"
	await tree.create_timer(1.0).timeout
	Input.action_press("move_forward")
	await tree.create_timer(2.5).timeout
	Input.action_release("move_forward")
	# The host's planet arrives every second.
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		if float((world.get("planet") as Dictionary).get("heat", 0.0)) == 777.0:
			break
	if float((world.get("planet") as Dictionary).get("heat", 0.0)) != 777.0:
		return "the host's planet values didn't arrive: %s" % [world.get("planet")]
	# Build a floor beside us: the host checks it and sends it back to everyone, us included.
	var me: VoidPlayer = world.get("player")
	me.global_position = Vector3(81, (world.get("terrain_gen") as TerrainGen).height(81, 81) + 0.3, 81)
	await tree.create_timer(0.5).timeout
	world.call("do_op", {"op": "place", "key": "cell:40:40", "kind": "floor", "y": 1.0, "extra": {}})
	var back := false
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		if (world.get("base") as Base).pieces.has("cell:40:40"):
			back = true
			break
	if not back:
		return "my floor never came back from the host"
	# Craft-from-chests through the host: 3 plate drawn from its chest arrive in my pack, then go back.
	var chest_cell := Vector2i(41, 40)
	var factory: Factory = world.get("factory")
	if not factory.machines.has(chest_cell) or factory.machines[chest_cell].input != {"plate": 5}:
		return "the host's chest didn't arrive with its 5 plate: %s" % [factory.machines.get(chest_cell)]
	var fetched := [false]
	var plate := Inventory.count(me.inventory, "plate")
	if not world.call("_fetch_for", {"plate": plate + 3}, func() -> void: fetched[0] = true):
		return "nothing to fetch from the host's chest"
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		if fetched[0]:
			break
	if not fetched[0] or Inventory.count(me.inventory, "plate") != plate + 3 or factory.machines[chest_cell].input != {"plate": 2}:
		return "fetching 3 plate through the host: done %s, pack %s, chest %s" % [fetched[0], me.inventory, factory.machines[chest_cell].input]
	world.call("do_op", {"op": "store", "key": "fac:41:40", "items": {"plate": 3}})
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		if factory.machines[chest_cell].input == {"plate": 5}:
			break
	if factory.machines[chest_cell].input != {"plate": 5} or Inventory.count(me.inventory, "plate") != plate:
		return "storing 3 plate through the host: pack %s, chest %s" % [me.inventory, factory.machines[chest_cell].input]
	# Building half a kilometre away is refused by the host.
	world.call("do_op", {"op": "place", "key": "cell:300:300", "kind": "floor", "y": 1.0, "extra": {}})
	await tree.create_timer(1.5).timeout
	if (world.get("base") as Base).pieces.has("cell:300:300"):
		return "the host let me build out of reach"
	# The host's crawler appears beside us, strikes, and we kill it for its loot.
	var health := me.vitals.health
	var c: Creature = null
	for i in 200:
		await tree.create_timer(0.05).timeout
		var remote: Dictionary = world.get("remote_creatures")
		# Wild creatures can roam in too; the host's crawler is the one beside us.
		for r: Creature in remote.values():
			if r.global_position.distance_to(me.global_position) < 6.0:
				c = r
		if c != null:
			break
	if c == null:
		return "the host's crawler never showed up here"
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		if me.vitals.health < health:
			break
	if me.vitals.health >= health:
		return "the crawler's blow never reached me"
	var hides := Inventory.count(me.inventory, "hide")
	for i in 20:
		if not is_instance_valid(c) or c.state == Creature.State.DEAD:
			break
		world.call("do_op", {"op": "hit", "cid": c.cid, "damage": 30.0, "stagger": 1.0})
		await tree.create_timer(0.3).timeout
	var looted := false
	for i in 60:
		await tree.create_timer(0.05).timeout
		if Inventory.count(me.inventory, "hide") > hides:
			looted = true
			break
	if not looted:
		return "killed the crawler but no loot came to me: %s" % [me.inventory]
	var paying := await _pay_on_return(world, me)
	if paying != "":
		return paying
	# Build a little ship beside us through the host, board it and climb.
	var gen: TerrainGen = world.get("terrain_gen")
	var at := Vector3(me.global_position.x + 6, gen.height(me.global_position.x + 6, me.global_position.z) + 4.0, me.global_position.z)
	world.call("do_op", {"op": "ship_place", "sid": 0, "cell": [0, 0, 0], "kind": "cockpit", "dir": 0, "at": at, "yaw": 0.0})
	var sb: ShipBody = null
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		var ships: Array = world.get("ships")
		if not ships.is_empty():
			sb = ships[0]
			break
	if sb == null:
		return "my new ship never came back from the host"
	world.call("do_op", {"op": "ship_place", "sid": sb.sid, "cell": [0, -1, 0], "kind": "ion_thruster", "dir": 3})
	await tree.create_timer(1.0).timeout
	if sb.ship.blocks.size() != 2:
		return "the thruster didn't join my ship: %s" % [sb.ship.blocks]
	world.call("do_op", {"op": "board", "sid": sb.sid})
	await tree.create_timer(1.0).timeout
	if me.piloting != sb:
		return "boarding through the host didn't put me in the cockpit"
	# Ship power is the host's to run: my cockpit draws with nothing to power it, and the host's word that
	# it's short reaches me; with no machines and no battery, my HUD shows no power readout.
	var hud: Node = world.get("hud")
	for i in 60:
		if sb.power_share == 0.0:
			break
		await tree.create_timer(0.05).timeout
	if sb.power_share != 0.0:
		return "the host's ship power never reached me (share %s)" % sb.power_share
	if hud.call("ship_power_text") != "":
		return "a ship with no machines or battery shows '%s'" % hud.call("ship_power_text")
	# So are its tanks: the host sets them, and they reach my copy with the ship sync.
	for i in WAIT:
		if is_equal_approx(sb.h2, 777.0) and is_equal_approx(sb.tank, 55.0):
			break
		await tree.create_timer(0.05).timeout
	if not is_equal_approx(sb.h2, 777.0) or not is_equal_approx(sb.tank, 55.0):
		return "the host's ship tanks never reached me (hydrogen %s, air %s)" % [sb.h2, sb.tank]
	var y0 := sb.global_position.y
	Input.action_press("jump")
	await tree.create_timer(3.0).timeout
	Input.action_release("jump")
	if sb.global_position.y < y0 + 3.0:
		return "flying through the host, my ship rose only %.2f m" % (sb.global_position.y - y0)
	# The host wears my cockpit; the wear shows on my copy, and I weld it through the host.
	for i in 200:
		await tree.create_timer(0.05).timeout
		if sb.wear.has(Vector3i.ZERO):
			break
	if not sb.wear.has(Vector3i.ZERO):
		return "the host's wear on my cockpit never showed here (wear %s)" % [sb.wear]
	me.inventory = Inventory.merge(me.inventory, {"plate": 2})
	var plates := Inventory.count(me.inventory, "plate")
	world.call("_weld", sb, Vector3i.ZERO, sb.global_position, Vector3.UP)
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		if sb.wear.is_empty():
			break
	if not sb.wear.is_empty() or Inventory.count(me.inventory, "plate") != plates - 1:
		return "welding through the host: wear %s, plate %d of %d" % [sb.wear, Inventory.count(me.inventory, "plate"), plates]
	# Out of the cockpit, high up by now: set down on the ground below rather than fall.
	world.call("do_op", {"op": "unboard", "sid": sb.sid})
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		if me.piloting == null:
			break
	var ground: TerrainGen = world.get("terrain_gen")
	me.velocity = Vector3.ZERO
	me.global_position = Vector3(me.global_position.x, ground.height(me.global_position.x, me.global_position.z) + 0.3, me.global_position.z)
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		if me.is_on_floor():
			break
	return await _packs(world, me)


## v14 PT16: a piece I build is paid for when the host's word of it comes back. The host's floor at
## cell:40:40 stands; this copy forgets it, as a copy does while the host's word of the other player's piece
## there is still on its way, and I build there with the real place_aimed: the host refuses, and my pack keeps
## the stone. A floor beside it the host takes, and then it costs me.
func _pay_on_return(world: Node, me: VoidPlayer) -> String:
	var tree := world.get_tree()
	var gen: TerrainGen = world.get("terrain_gen")
	var base: Base = world.get("base")
	me.inventory = Inventory.merge(me.inventory, {"fabricator_kit": 1, "stone": 8})
	me.global_position = Vector3(81, gen.height(81, 85) + 0.3, 85)
	me.velocity = Vector3.ZERO
	# Facing away from the floor, so the bench stands behind me, out of the aim.
	me.view_yaw = PI
	await tree.physics_frame
	world.call("_on_place", "fabricator_kit")
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		if world.call("stations_within", me.global_position, VoidBuild.FABRICATOR_RANGE).has("fabricator"):
			break
	if not world.call("stations_within", me.global_position, VoidBuild.FABRICATOR_RANGE).has("fabricator"):
		return "my fabricator never came back from the host"
	var held: Dictionary = base.pieces["cell:40:40"].duplicate()
	base.remove("cell:40:40")
	world.set("_build_kind", "floor")
	if not await _aim(world, me, Vector3(81, gen.height(81, 81), 81), "cell:40:40"):
		return "couldn't aim at cell:40:40 (aimed %s)" % world.call("_aimed_key")
	var stone := Inventory.count(me.inventory, "stone")
	if not world.call("place_aimed"):
		return "place_aimed wouldn't build on the spot this copy thinks is free"
	await tree.create_timer(1.5).timeout
	if Inventory.count(me.inventory, "stone") != stone:
		return "the host refused my floor on its taken spot, but my pack paid %d stone for it" % (stone - Inventory.count(me.inventory, "stone"))
	base.place("cell:40:40", held.kind, held.y)
	# Away from that floor (it was set at a height of its own), so this one goes on the ground.
	if not await _aim(world, me, Vector3(77, gen.height(77, 85), 85), "cell:38:42"):
		return "couldn't aim at cell:38:42 (aimed %s)" % world.call("_aimed_key")
	if not world.call("place_aimed"):
		return "place_aimed wouldn't build a floor at cell:38:42"
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		if base.pieces.has("cell:38:42"):
			break
	await tree.process_frame
	if not base.pieces.has("cell:38:42") or Inventory.count(me.inventory, "stone") != stone - 4:
		return "a floor the host took: built %s, stone %d of %d" % [base.pieces.has("cell:38:42"), Inventory.count(me.inventory, "stone"), stone - 4]
	return ""


## Point my camera so the build ray lands on `point` (nudged until it does), and say if it aims at `key`.
func _aim(world: Node, me: VoidPlayer, point: Vector3, key: String) -> bool:
	var tree := world.get_tree()
	var target := point
	for i in 12:
		var d := (target - me.camera.global_position).normalized()
		me.view_yaw = atan2(-d.x, -d.z)
		me.view_pitch = asin(clampf(d.y, -1.0, 1.0))
		await tree.process_frame
		await tree.physics_frame
		var hit: Variant = world.call("_aim_point")
		if i < 3 or hit == null:
			continue
		var err := Vector2(point.x - (hit as Dictionary).position.x, point.z - (hit as Dictionary).position.z)
		if err.length() < 0.05:
			break
		target += Vector3(err.x, 0, err.y)
	return world.call("_aimed_key") == key


## My dropped pack is the shared world's: it comes back from the host as mine (by the key the host gave
## me), the host's thief robs it, and I walk up to the haul it dropped and take it. Then I leave and
## rejoin with the host's token.
func _packs(world: Node, me: VoidPlayer) -> String:
	var tree := world.get_tree()
	var key := Net.game_key
	if key == 0 or not Net.valid_token(Net.token_for(Net.joined_at)):
		return "the host never gave me a key and token (key %d, token %s)" % [key, Net.token_for(Net.joined_at)]
	var spot := me.global_position + Vector3(40, 0, 0)
	# The host takes a guest's drop only as far as the pack it last told it of (Net.guest_drop), so the
	# stone and ice are carried first, told of, and leave the pack as they drop, as a death drop does.
	me.inventory = Inventory.add(Inventory.add(me.inventory, "stone", 7), "ice", 2)
	await tree.create_timer(0.5).timeout
	world.call("do_op", {"op": "pack_drop", "x": spot.x, "z": spot.z, "items": {"stone": 7, "ice": 2}})
	me.inventory = Inventory.pay(me.inventory, {"stone": 7, "ice": 2})
	var caches: Array = world.get("caches")
	var mine := func() -> Array: return caches.filter(func(c: Cache) -> bool: return is_instance_valid(c) and c.owner_key == key)
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		if mine.call().any(func(c: Cache) -> bool: return c.items == {"stone": 7, "ice": 2}):
			break
	if not mine.call().any(func(c: Cache) -> bool: return c.items == {"stone": 7, "ice": 2}):
		return "my dropped pack never came back from the host as mine: %s" % [caches.map(func(c: Cache) -> Array: return [c.pid, c.owner_key, c.items])]
	# The host's thief takes the stone and dies; its haul falls here too, still mine.
	var haul: Cache = null
	for i in 600:
		await tree.create_timer(0.05).timeout
		for c: Cache in mine.call():
			if c.items == {"stone": 7}:
				haul = c
		if haul != null:
			break
	if haul == null:
		return "the thief's haul never showed here as mine: %s" % [caches.map(func(c: Cache) -> Array: return [c.pid, c.owner_key, c.items])]
	if not mine.call().any(func(c: Cache) -> bool: return c.items == {"ice": 2}):
		return "the robbed pack didn't keep its ice here: %s" % [caches.map(func(c: Cache) -> Array: return [c.pid, c.owner_key, c.items])]
	var stone := Inventory.count(me.inventory, "stone")
	var hid := haul.pid
	me.global_position = haul.global_position + Vector3(0, 0.3, 0)
	for i in WAIT:
		await tree.create_timer(0.05).timeout
		if Inventory.count(me.inventory, "stone") == stone + 7:
			break
	if Inventory.count(me.inventory, "stone") != stone + 7 or world.call("_pack", hid) != null:
		return "walking onto the haul: stone %d of %d, pack still here %s" % [Inventory.count(me.inventory, "stone"), stone + 7, world.call("_pack", hid) != null]
	# Leave and come back: the token the host gave me gets me the same key.
	var at := Net.joined_at
	var token := Net.token_for(at)
	Net.leave()
	await tree.create_timer(1.0).timeout
	Net.join(at.rsplit(":", true, 1)[0], int(at.rsplit(":", true, 1)[1]))
	for i in 600:
		await tree.create_timer(0.05).timeout
		if Net.joined and Net.game_key != 0:
			break
	if Net.game_key != key or Net.token_for(at) != token:
		var mp := Net.multiplayer.multiplayer_peer
		return "rejoining with my token: key %d (was %d), token %s (was %s); role %d, world %s, connection %s" % [Net.game_key, key, Net.token_for(at), token, Net.role, Net.joined, mp.get_connection_status() if mp != null else "none"]
	# v14 PT16: my pack hasn't changed since I left, but the host hears of it again (it checks).
	for i in WAIT:
		var back: VoidPlayer = tree.current_scene.get("player")
		if int(Net.get("_pack_sent")) == back.inventory.hash():
			break
		await tree.create_timer(0.05).timeout
	await tree.create_timer(1.0).timeout
	return ""
