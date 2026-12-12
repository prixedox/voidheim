## Co-op, host side (run with --host): place a floor so the guest can tell it got this world, then wait
## for a guest to join and be seen; the guest's building and its use of a chest must reach this world.
## I carry a shield and wear a suit for the guest to see on my copy, and wear its ship's cockpit for it to
## see and weld. Once it's here I move the game-wide progress on (a milestone and a Beacon phase): it
## must reach the guest. The guest's ship remembers it built it by the player key I issued the guest (I
## run with --key=1111; the guest's key is mine to give, against a secret token), through a save, so its
## turrets credit the guest while it's here. The guest's dropped pack shows here and goes into the save;
## a thief of mine robs it and dies, and what it drops is still the guest's, for the guest to pick up.
## The guest leaves and rejoins with its token: I know it by the same key, and it tells me its pack again.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	# Before anything else, so a guest joining early still gets it.
	var gen: TerrainGen = main.get("terrain_gen")
	(main.get("base") as Base).place("cell:9:9", "floor", gen.height(19, 19) + 0.1)
	# A chest by where the guest will stand: it draws plate from it and stores it back.
	(main.get("base") as Base).place("fac:41:40", "chest", gen.height(83, 81) + 0.1, {"dir": 0})
	main.call("_factory_add", "fac:41:40", (main.get("base") as Base).pieces["fac:41:40"])
	(main.get("factory") as Factory).machines[Vector2i(41, 40)].input = {"plate": 5}
	main.set("planet", {"heat": 777.0})
	var me: VoidPlayer = main.get("player")
	me.inventory = Inventory.merge(me.inventory, {"iron_shield": 1, "cobalt_suit": 1})
	var seen := false
	for i in 1200:
		await tree.create_timer(0.05).timeout
		if not Net.others.is_empty() and (tree.current_scene.get("_puppets") as Dictionary).size() == 1:
			seen = true
			break
	if not seen:
		return "no guest showed up within 60 s (others %s)" % [Net.others]
	var save: SaveData = main.get("save")
	save.milestone = 2
	save.milestone_paid = {"circuit": 5}
	save.beacon = 1
	save.beacon_paid = {"rod": 7}
	# The guest dodges and walks first: its copy here must boost and leave boot prints.
	var copy: PilotRig = (tree.current_scene.get("_puppets") as Dictionary).values()[0]
	var copy_body: BodyMesh = copy.get("_body")
	var tracks: Tracks = main.get("tracks")
	var dodge_seen := false
	# The guest builds a floor beside itself; it must appear here. Its steps before that may take up to
	# about 45 s on a loaded machine (each waits on its own bound), so wait out all of them.
	for i in 1200:
		await tree.create_timer(0.05).timeout
		dodge_seen = dodge_seen or copy_body.is_dodging()
		if (main.get("base") as Base).pieces.has("cell:40:40"):
			break
	if not dodge_seen:
		return "the guest's dodge never showed on its copy"
	if tracks.showing() == 0:
		return "the guest walked but its copy left no boot prints"

	if not (main.get("base") as Base).pieces.has("cell:40:40"):
		return "the guest's floor never reached the host (pieces %s)" % [(main.get("base") as Base).pieces.keys()]
	# A crawler beside the guest: it strikes them once, then the guest fights it.
	var puppets: Dictionary = main.get("_puppets")
	var guest_rig: Node3D = puppets.values()[0]
	var c: Creature = main.call("spawn_creature", "crawler", guest_rig.global_position + Vector3(2, 0, 0))
	c.target = guest_rig
	await tree.create_timer(1.0).timeout
	main.call("_on_creature_struck", c, 20.0)
	for i in 600:
		await tree.create_timer(0.05).timeout
		if not is_instance_valid(c) or c.state == Creature.State.DEAD:
			break
	if is_instance_valid(c) and c.state != Creature.State.DEAD:
		return "the guest never killed the crawler (hp %s, last hit by %s)" % [c.hp, c.last_hit_by]
	# The guest builds a ship, boards it and climbs: here, the ship it flies must rise.
	var ships: Array = main.get("ships")
	var start_y := 0.0
	for i in 600:
		await tree.create_timer(0.05).timeout
		var flown := ships.filter(func(s: ShipBody) -> bool: return is_instance_valid(s) and s.pilot_peer != 0)
		if flown.is_empty():
			continue
		var sb: ShipBody = flown[0]
		if start_y == 0.0:
			start_y = sb.global_position.y
			# It remembers its builder by the guest's player key, through a save; unflown, its turrets
			# would credit the guest.
			if sb.builder == 0 or sb.builder == Net.key or sb.builder != Net.keys.get(sb.pilot_peer, -1) or Net.peer_of(sb.builder) != sb.pilot_peer:
				return "the guest's ship didn't remember its builder by key (builder %d, guest keys %s)" % [sb.builder, Net.keys]
			var kept: Array = (SaveData.parse(main.call("snapshot")).data as SaveData).ships.filter(func(d: Dictionary) -> bool: return d.sid == sb.sid)
			if kept.is_empty() or kept[0].builder != sb.builder:
				return "the guest's ship lost its builder in a save: %s" % [kept]
			if ShipBody.turret_credit(0, Net.peer_of(sb.builder), Array(main.multiplayer.get_peers())) != sb.pilot_peer:
				return "an unflown guest's ship's turrets wouldn't credit the guest"
			# Its tanks are mine to keep: the guest must hear them with the ship sync.
			sb.h2 = 777.0
			sb.tank = 55.0
		elif sb.global_position.y > start_y + 3.0:
			# Wear its cockpit here, the authority's copy: the guest must see it and weld it through me.
			sb.damage(Vector3i.ZERO, 60.0)
			var welded := false
			for j in 300:
				await tree.create_timer(0.05).timeout
				if sb.wear.is_empty():
					welded = true
					break
			if not welded:
				return "the guest never welded its worn cockpit (wear %s)" % [sb.wear]
			# Stay up a little so the guest can finish its own checks.
			await tree.create_timer(2.0).timeout
			var chest: Dictionary = (main.get("factory") as Factory).machines[Vector2i(41, 40)].input
			if chest != {"plate": 5}:
				return "after the guest drew 3 plate and stored them back the chest holds %s" % [chest]
			# The guest by its key, not as the pilot: it has left the cockpit by now, and a pilot_peer of 0 made
			# its old connection count as its rejoining (v14 M2).
			return await _packs(main, Net.peer_of(sb.builder), sb.builder)
	return "the guest's ship never climbed here (ships %d, start %s)" % [ships.size(), start_y]


## The guest (`peer`, key `key`) drops a pack: it shows here as the guest's and is saved with the world; a
## thief robs it, and its haul falls where it dies, still the guest's; the guest picks that up. Then the
## guest leaves and rejoins, and its token gets it the same key.
func _packs(main: Node, peer: int, key: int) -> String:
	var tree := main.get_tree()
	# No wild thief gets there first.
	main.set("_spawn_timer", 1.0e9)
	var caches: Array = main.get("caches")
	var pack: Cache = null
	for i in 1200:
		await tree.create_timer(0.05).timeout
		for c: Cache in caches:
			if c.owner_key == key and c.items == {"stone": 7, "ice": 2}:
				pack = c
		if pack != null:
			break
	if pack == null:
		return "the guest's dropped pack never showed here (packs %s)" % [caches.map(func(c: Cache) -> Array: return [c.pid, c.owner_key, c.items])]
	var saved: Array = (SaveData.parse(main.call("snapshot")).data as SaveData).caches.filter(func(d: Dictionary) -> bool: return d.id == pack.pid)
	if saved.size() != 1 or saved[0].owner != key or saved[0].items != pack.items:
		return "the guest's pack didn't go into the save as theirs: %s" % [saved]
	# Beyond the pack from the guest, out of its sight.
	var c: Creature = main.call("spawn_creature", "rag_scuttler", pack.global_position + Vector3(20, 0, 0))
	for i in 400:
		await tree.create_timer(0.05).timeout
		if not is_instance_valid(c) or not c.carried.is_empty():
			break
	if not is_instance_valid(c):
		return "my scuttler went before it reached the guest's pack"
	if c.carried != {"stone": 7} or not is_instance_valid(pack) or pack.items != {"ice": 2}:
		return "my scuttler 20 m from the guest's pack carried off %s, leaving %s" % [c.carried, pack.items if is_instance_valid(pack) else "nothing"]
	c.take_hit(1000.0, c.global_position + Vector3(1, 0, 0), 1.0)
	await tree.physics_frame
	var haul: Array = caches.filter(func(k: Cache) -> bool: return k.items == {"stone": 7})
	if haul.size() != 1 or (haul[0] as Cache).owner_key != key:
		return "the scuttler's haul didn't fall as the guest's pack: %s" % [caches.map(func(k: Cache) -> Array: return [k.pid, k.owner_key, k.items])]
	var hid: int = (haul[0] as Cache).pid
	for i in 600:
		await tree.create_timer(0.05).timeout
		if main.call("_pack", hid) == null:
			break
	if main.call("_pack", hid) != null:
		return "the guest never picked up the scuttler's haul"
	# The guest leaves and comes back with the token I gave it.
	if peer == 0:
		return "the guest's peer is unknown, so its rejoining can't be told from its staying"
	for i in 900:
		await tree.create_timer(0.05).timeout
		var back: Array = Net.keys.keys().filter(func(id: int) -> bool: return id != peer)
		if not back.is_empty():
			if Net.keys[back[0]] != key:
				return "the guest rejoined as key %d, not its %d" % [Net.keys[back[0]], key]
			# Stay up until it has finished its side and gone (v14 M2: three seconds weren't enough under
			# load, and the guest, its key not yet heard, was left alone).
			# v14 PT16: its pack is the same as when it left, but it tells me of it again, so a pack it drops is
			# still checked against it.
			var heard := false
			for j in 1200:
				await tree.create_timer(0.05).timeout
				heard = heard or Net.packs.has(back[0])
				if main.multiplayer.get_peers().is_empty():
					break
			if not heard:
				return "the rejoined guest never told me what its pack holds (packs %s)" % [Net.packs]
			return ""
	return "the guest never rejoined (keys %s)" % [Net.keys]
