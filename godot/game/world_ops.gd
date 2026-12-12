## Co-op world ops, moved out of Main: every change to the shared world is an op ({op: kind, …}) that the
## world's authority validates (validate) and every copy then applies (apply). Main keeps validate_op and
## apply_op as the entry points Net and the checks call. Static, on the running Main.
class_name WorldOps
extends RefCounted



## Is this change one a player may make? "" if so, else why not. Guests' changes are untrusted input.
static func validate(main: Main, op: Dictionary, peer: int) -> String:
	var kind: String = str(op.get("op", ""))
	var near: Vector3 = main.player.global_position if peer == main.multiplayer.get_unique_id() else (Net.others.get(peer, {}) as Dictionary).get("pos", Vector3(INF, 0, 0))
	match kind:
		"place":
			if typeof(op.get("key")) != TYPE_STRING or not VoidBuild.PIECES.has(op.get("kind")) or typeof(op.get("y")) != TYPE_FLOAT or typeof(op.get("extra")) != TYPE_DICTIONARY:
				return "malformed place"
			if op.has("paid") and not Storage.valid_items(op.paid):
				return "malformed place"
			if VoidBuild.key_at(op.kind, Vector3(VoidBuild.cell_centre(VoidBuild._cell_from(op.key)).x, 0, VoidBuild.cell_centre(VoidBuild._cell_from(op.key)).y)) == "" or main.base.pieces.has(op.key):
				return "spot taken or not a grid place"
			if VoidBuild.blocked(main.base.pieces, op.key, op.kind, int((op.extra as Dictionary).get("dir", 0))) != "":
				return "blocked: %s" % VoidBuild.blocked(main.base.pieces, op.key, op.kind, int((op.extra as Dictionary).get("dir", 0)))
			if main._key_distance(op.key, near) > Main.BUILD_REACH + 6.0:
				return "out of reach"
		"paste":
			if typeof(op.get("pieces")) != TYPE_DICTIONARY or (op.pieces as Dictionary).is_empty() or (op.pieces as Dictionary).size() > Blueprint.MAX_PIECES:
				return "malformed paste"
			var closest := INF
			for key: Variant in op.pieces:
				var piece: Variant = op.pieces[key]
				if typeof(key) != TYPE_STRING or typeof(piece) != TYPE_DICTIONARY or not VoidBuild.PIECES.has((piece as Dictionary).get("kind")) or typeof((piece as Dictionary).get("y")) != TYPE_FLOAT:
					return "malformed paste piece"
				if main.base.pieces.has(key):
					return "spot taken"
				closest = minf(closest, main._key_distance(key, near))
			if closest > Main.BUILD_REACH + 6.0:
				return "out of reach"
		"knock":
			if typeof(op.get("key")) != TYPE_STRING or not main.base.pieces.has(op.key) or not LifeSupport.knockable(main.base.pieces[op.key].kind):
				return "nothing to knock out"
			# A meteor falls around whoever it fell on, or on the base during a shower.
			var window := floori(main.sky.time / VoidWeather.WINDOW)
			var shower := Meteors.shower(main.save.world_seed, window, Meteors.at_night(window, main.save.body, float(main.planet.get("heat", 0.0))), main._pressure())
			if main._key_distance(op.key, near) > Meteors.FAR + LifeSupport.KNOCK_REACH + 6.0 and not shower:
				return "out of reach"
		"wear":
			if typeof(op.get("key")) != TYPE_STRING or not main.base.pieces.has(op.key) or not Factory.SOURCES.has(main.base.pieces[op.key].kind):
				return "nothing a storm can wear"
			if VoidWeather.storm(main.save.world_seed, main.sky.time, main.planet) <= 0.0:
				return "no storm blowing"
		"repair":
			if typeof(op.get("key")) != TYPE_STRING or not main.base.is_offline(op.key):
				return "nothing to repair"
			if main._key_distance(op.key, near) > Main.BUILD_REACH + 6.0:
				return "out of reach"
		"remove", "take", "recipe", "dest", "filter":
			if typeof(op.get("key")) != TYPE_STRING or not main.base.pieces.has(op.key):
				return "no such piece"
			if main._key_distance(op.key, near) > Main.BUILD_REACH + 6.0:
				return "out of reach"
			if kind == "recipe" and not (Factory.MACHINES.get(main.base.pieces[op.key].kind, {}).get("recipes", []) as Array).has(op.get("recipe")):
				return "machine can't make that"
			if kind == "dest" and not (op.get("dest") == "" or SolarSystem.BODIES.has(op.get("dest"))):
				return "unknown body"
			if kind == "filter" and not (op.get("filter") == "" or Factory.cargo_items().has(op.get("filter"))):
				return "not cargo"
		"plant", "harvest":
			if typeof(op.get("key")) != TYPE_STRING or not main.base.pieces.has(op.key) or not Farm.is_planter(main.base.pieces[op.key].kind):
				return "no such planter"
			if main._key_distance(op.key, near) > Main.BUILD_REACH + 6.0:
				return "out of reach"
			var bp: Dictionary = main.base.pieces[op.key]
			if kind == "plant" and (bp.has("crop") or not Farm.CROPS.has(op.get("crop"))):
				return "planter taken or no such crop"
			if kind == "harvest" and (not bp.has("crop") or not Farm.ripe(bp.crop, bp.since, main.sky.time, bp.kind)):
				return "nothing ripe"
		"deliver":
			if typeof(op.get("key")) != TYPE_STRING or not main.base.pieces.has(op.key) or main.base.pieces[op.key].kind != "terminal":
				return "no such terminal"
			if main._key_distance(op.key, near) > Main.BUILD_REACH + 6.0:
				return "out of reach"
			if not Storage.valid_items(op.get("items")) or (op.items as Dictionary).is_empty():
				return "malformed items"
			# Two players handing in at once: the later one's delivery may be for a tier already closed.
			if int(op.get("tier", -1)) != main.save.milestone or Milestones.takes(main.save.milestone, main.save.milestone_paid, op.items, main.ladder()) != op.items:
				return "the milestone doesn't take that"
		"beacon_deliver":
			if typeof(op.get("key")) != TYPE_STRING or not main.base.pieces.has(op.key) or main.base.pieces[op.key].kind != "beacon":
				return "no such beacon"
			if main._key_distance(op.key, near) > Main.BUILD_REACH + 6.0:
				return "out of reach"
			if not Storage.valid_items(op.get("items")) or (op.items as Dictionary).is_empty():
				return "malformed items"
			if int(op.get("phase", -1)) != main.save.beacon or Milestones.takes(main.save.beacon, main.save.beacon_paid, op.items, main.ladder(Beacon.PHASES)) != op.items:
				return "the beacon doesn't take that"
		"buy":
			if typeof(op.get("key")) != TYPE_STRING or not main.base.pieces.has(op.key) or main.base.pieces[op.key].kind != "terminal":
				return "no such terminal"
			if main._key_distance(op.key, near) > Main.BUILD_REACH + 6.0:
				return "out of reach"
			if typeof(op.get("item")) != TYPE_STRING or not Sink.SHOP.has(op.item):
				return "the terminal doesn't sell that"
			if main.save.credits < int(Sink.SHOP[op.item]):
				return "not enough credits"
		"draw", "store":
			var fuelling := kind == "store" and typeof(op.get("key")) == TYPE_STRING and main.base.pieces.has(op.key) and Factory.GENERATORS.has(main.base.pieces[op.key].kind)
			if typeof(op.get("key")) != TYPE_STRING or not main.base.pieces.has(op.key) or (not Factory.is_store(main.base.pieces[op.key].kind) and not fuelling):
				return "no such chest"
			if fuelling and typeof(op.get("items")) == TYPE_DICTIONARY and (op.items as Dictionary).keys().any(func(id: Variant) -> bool: return not Factory.takes_fuel(main.base.pieces[op.key].kind, str(id))):
				return "that generator doesn't burn that"
			# Drawing reaches every chest in the base; storing is done standing at one.
			if main._key_distance(op.key, near) > (Storage.REACH if kind == "draw" else Main.BUILD_REACH) + 6.0:
				return "out of reach"
			if not Storage.valid_items(op.get("items")):
				return "malformed items"
			if kind == "draw" and typeof(op.get("fetch")) != TYPE_INT and typeof(op.get("fetch")) != TYPE_FLOAT:
				return "malformed draw"
		"mined":
			if typeof(op.get("id")) != TYPE_STRING or (op.id as String).length() > 32:
				return "malformed mined"
		"hit", "stun":
			if typeof(op.get("cid")) != TYPE_INT and typeof(op.get("cid")) != TYPE_FLOAT:
				return "malformed %s" % kind
			var c := main._creature(int(op.cid))
			if c == null:
				return "no such creature"
			var reach := Ranged.REACH + 5.0 if op.get("ranged", false) else Main.MELEE_RANGE + float(c.def.size) + 3.0
			if c.global_position.distance_to(near) > reach:
				return "out of reach"
			# The strongest blade's heavy swing, with room to spare.
			if kind == "hit" and (typeof(op.get("damage")) != TYPE_FLOAT or float(op.damage) < 0.0 or float(op.damage) > main._strongest_blow()):
				return "implausible damage"
			if kind == "hit" and (typeof(op.get("stagger")) != TYPE_FLOAT or float(op.stagger) < 1.0 or float(op.stagger) > VoidCombat.HEAVY_STAGGER):
				return "implausible stagger"
		"ship_place", "ship_unplace", "ship_hit":
			var cell: Variant = op.get("cell")
			if typeof(cell) != TYPE_ARRAY or (cell as Array).size() != 3 or (cell as Array).any(func(v: Variant) -> bool: return (typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT) or absf(float(v)) > 100.0):
				return "malformed ship cell"
			var sid := int(op.get("sid", -1))
			var sb := main._ship(sid)
			if kind == "ship_place":
				if not Ship.BLOCKS.has(op.get("kind")) or int(op.get("dir", -1)) < 0 or int(op.get("dir", -1)) > 5:
					return "unknown block"
				if Milestones.ship_tier_of(op.kind) > main.save.milestone:
					return "that block opens at a later milestone"
				if sid == 0:
					if typeof(op.get("at")) != TYPE_VECTOR3 or (op.at as Vector3).distance_to(near) > Main.BUILD_REACH + 6.0 or typeof(op.get("yaw")) != TYPE_FLOAT:
						return "new ship out of reach"
					if typeof(op.get("large", false)) != TYPE_BOOL or not Ship.fits_grid(op.kind, op.get("large", false)):
						return "that block isn't made for this grid"
					return ""
				if sb != null and not sb.ship.fits(op.kind):
					return "that block isn't made for this grid"
			if sb == null:
				return "no such ship"
			if sb.global_position.distance_to(near) > Main.BUILD_REACH + 20.0:
				return "out of reach"
			if kind == "ship_hit" and (typeof(op.get("damage")) != TYPE_FLOAT or float(op.damage) > 60.0):
				return "implausible damage"
		"ship_weld":
			var sb := main._ship(int(op.get("sid", -1)))
			var cell: Variant = op.get("cell")
			if sb == null or typeof(cell) != TYPE_ARRAY or (cell as Array).size() != 3 or (cell as Array).any(func(v: Variant) -> bool: return typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT):
				return "malformed weld"
			if not Ship.in_reach(sb.global_position, sb.pilot_peer, near, peer):
				return "out of reach (%.0f m)" % sb.global_position.distance_to(near)
		"hold_stow", "hold_take":
			var sb := main._ship(int(op.get("sid", -1)))
			if sb == null:
				return "no such ship"
			if not Ship.in_reach(sb.global_position, sb.pilot_peer, near, peer):
				return "out of reach (%.0f m)" % sb.global_position.distance_to(near)
			if kind == "hold_stow" and (not Storage.valid_items(op.get("items")) or (op.items as Dictionary).is_empty()):
				return "malformed items"
		"dig":
			if not TerrainGen.DIGS.has(op.get("tool")) or typeof(op.get("x")) != TYPE_FLOAT or typeof(op.get("z")) != TYPE_FLOAT or not is_finite(float(op.x)) or not is_finite(float(op.z)):
				return "malformed dig"
			var n: Variant = op.get("n", 1)
			if not typeof(n) in [TYPE_INT, TYPE_FLOAT] or int(n) < 1 or int(n) > 8:
				return "malformed dig"
			if Vector2(float(op.x) - near.x, float(op.z) - near.z).length() > (Main.REACH + 6.0 if op.tool == "hand" else Main.BUILD_REACH + 20.0):
				return "out of reach"
		"hold_spend":
			if peer != main.multiplayer.get_unique_id():
				return "only the host spends from holds"
			if main._ship(int(op.get("sid", -1))) == null or not Storage.valid_items(op.get("items")):
				return "malformed spend"
		"refine":
			if peer != main.multiplayer.get_unique_id():
				return "only the host runs refineries"
			var sb := main._ship(int(op.get("sid", -1)))
			if sb == null or typeof(op.get("batches")) != TYPE_INT or int(op.batches) < 1 or int(op.batches) > sb.ship.refine_batches():
				return "malformed refine"
		"tank_feed":
			if peer != main.multiplayer.get_unique_id():
				return "only the host feeds station tanks"
			var sb := main._ship(int(op.get("sid", -1)))
			if sb == null or typeof(op.get("cells")) != TYPE_INT or typeof(op.get("canisters")) != TYPE_INT or int(op.cells) < 0 or int(op.cells) > 1 or int(op.canisters) < 0 or int(op.canisters) > 1:
				return "malformed tank feed"
		"assemble":
			if peer != main.multiplayer.get_unique_id():
				return "only the host runs assemblers"
			var sb := main._ship(int(op.get("sid", -1)))
			if sb == null or not Ship.assembles().has(op.get("recipe")) or typeof(op.get("batches")) != TYPE_INT or int(op.batches) < 1 or int(op.batches) > sb.ship.assemblers():
				return "malformed assemble"
		"assembly", "refuel", "station_load", "station_unload", "air_draw":
			var sb := main._ship(int(op.get("sid", -1)))
			if sb == null:
				return "no such ship"
			if sb.global_position.distance_to(near) > Main.BUILD_REACH + 20.0 * sb.ship.grows(1):
				return "out of reach"
			if kind == "assembly" and (sb.ship.assemblers() == 0 or not (op.get("recipe") == "" or Ship.assembles().has(op.get("recipe")))):
				return "no assembler, or it can't make that"
			if kind == "refuel" and (typeof(op.get("cells")) != TYPE_INT or int(op.cells) < 1 or int(op.cells) > 10000):
				return "malformed refuel"
			if kind == "air_draw" and (sb.pilot_peer != peer or not op.get("air") is float or not is_finite(op.air) or float(op.air) < 0.0 or float(op.air) > 50.0):
				return "malformed air draw"
			if kind in ["station_load", "station_unload"]:
				var port := main._ship(int(op.get("port", -1)))
				if port == null or typeof(op.get("item")) != TYPE_STRING or not sb.ship.docks_at(port.ship) or not sb.connects_to(port):
					return "not docked at that station"
		"board", "unboard", "dock":
			var sb := main._ship(int(op.get("sid", -1)))
			if sb == null:
				return "no such ship"
			if kind == "board" and (sb.pilot_peer != 0 or not sb.ship.has_cockpit() or sb.global_position.distance_to(near) > Main.BUILD_REACH + 8.0):
				return "can't board"
			if kind in ["unboard", "dock"] and sb.pilot_peer != peer:
				return "not your ship"
		"loot_point":
			var pt := main.points.near(near, Points.REACH + 6.0)
			if pt.is_empty() or pt.id != op.get("id") or main.save.looted.has(op.id):
				return "no such point in reach, or already searched"
		"loot_vault":
			var v: Array = main.vaults.filter(func(d: Dictionary) -> bool: return d.id == op.get("id"))
			if v.is_empty() or main.save.looted.has(op.id):
				return "no such vault, or already searched"
			if Vaults.locker(v[0]).distance_to(near) > Vaults.REACH + 6.0:
				return "out of reach"
		"loot_wreck":
			if not main.wrecks.has(op.get("id")) or main.save.looted.has(op.id):
				return "no such wreck, or already searched"
			if (main.wrecks[op.id].node as Node3D).global_position.distance_to(near) > Wrecks.REACH + 6.0:
				return "out of reach"
		"summon":
			if not Bosses.DEFS.has(op.get("boss")) or Bosses.DEFS[op.boss].body != main.save.body or main.defeated.has(op.boss) or main.boss != null or main.rite_boss != "":
				return "can't summon that now"
			if not Bosses.awake(op.boss, main._home_planet()):
				return "it still sleeps"
			if (main.altars[op.boss] as Altar).global_position.distance_to(near) > Altar.REACH + 4.0:
				return "not at the lair"
		"pack_drop":
			if typeof(op.get("x")) != TYPE_FLOAT or typeof(op.get("z")) != TYPE_FLOAT or not is_finite(float(op.x)) or not is_finite(float(op.z)):
				return "malformed pack"
			if not Storage.valid_items(op.get("items")) or typeof(op.get("replace", false)) != TYPE_BOOL or ((op.items as Dictionary).is_empty() and not op.get("replace", false)):
				return "malformed pack"
			# A player drops where they fell (or last stood, over the void); the authority's thieves anywhere.
			if peer != main.multiplayer.get_unique_id() and Vector2(float(op.x) - near.x, float(op.z) - near.z).length() > 60.0:
				return "out of reach"
			if peer != main.multiplayer.get_unique_id() and Inventory.total_weight(op.items) > Cache.MAX_GUEST_WEIGHT:
				return "more than a body carries"
		"pack_take":
			var pack := main._pack(int(op.get("pid", 0))) if typeof(op.get("pid")) in [TYPE_INT, TYPE_FLOAT] else null
			if pack == null:
				return "no such pack"
			if pack.global_position.distance_to(near) > Cache.PICKUP_RADIUS + 6.0:
				return "out of reach"
		"pack_steal":
			if peer != main.multiplayer.get_unique_id():
				return "only the world's authority runs thieves"
			var pack := main._pack(int(op.get("pid", 0))) if typeof(op.get("pid")) in [TYPE_INT, TYPE_FLOAT] else null
			if pack == null or not Storage.valid_items(op.get("items")) or Storage.clamp_to(op.items, pack.items) != op.items or not Creatures.DEFS.has(op.get("thief")):
				return "nothing to steal"
		"station":
			if not Station.KINDS.values().has(op.get("kind")) or typeof(op.get("x")) != TYPE_FLOAT or typeof(op.get("z")) != TYPE_FLOAT or typeof(op.get("yaw")) != TYPE_FLOAT:
				return "malformed station"
			if Vector2(float(op.x) - near.x, float(op.z) - near.z).length() > 12.0:
				return "out of reach"
		_:
			return "unknown change %s" % kind
	return ""


## Make a change happen in this copy of the world (every player's copy gets the same ones).
static func apply(main: Main, op: Dictionary) -> void:
	var mine: bool = int(op.get("by", 0)) == main.multiplayer.get_unique_id() or Net.role == Net.Role.OFFLINE
	match str(op.op):
		"dig":
			var shape: Array = TerrainGen.DIGS[op.tool]
			main.terrain.reshape(main.terrain_gen.dig(float(op.x), float(op.z), float(shape[0]), float(shape[1]) * int(op.get("n", 1))))
		"place":
			# shortcut: like a store, the builder's pack pays only now, so two placings sent in the same instant
			# with the cost of one in hand build both, the second paying what is left.
			if mine and op.get("paid") is Dictionary:
				main.player.inventory = Inventory.pay(main.player.inventory, Storage.clamp_to(op.paid, main.player.inventory))
			if main.base.pieces.has(op.key):
				return
			main.base.place(op.key, op.kind, float(op.y), op.extra)
			main.base.rise(op.key)
			if str(op.key).begins_with("fac:"):
				main._factory_add(op.key, main.base.pieces[op.key])
		"paste":
			for key: String in op.pieces:
				if main.base.pieces.has(key):
					continue
				var piece: Dictionary = (op.pieces[key] as Dictionary).duplicate()
				var kind: String = piece.kind
				var y := float(piece.y)
				piece.erase("kind")
				piece.erase("y")
				main.base.place(key, kind, y, piece)
				main.base.rise(key)
				if key.begins_with("fac:"):
					main._factory_add(key, main.base.pieces[key])
		"remove":
			if not main.base.pieces.has(op.key):
				return
			if str(op.key).begins_with("fac:"):
				main.factory.remove(VoidBuild._cell_from(op.key), VoidBuild.level_of(op.key))
			main.base.remove(op.key, true)
			if mine:
				main.player.inventory = Inventory.merge(main.player.inventory, op.get("items", {}))
		"mined":
			main.nodes.remove_node(op.id)
		"pack_drop":
			if op.get("replace", false):
				for c: Cache in main.caches.duplicate():
					if c.owner_key == int(op.owner) or c.owner_key == 0:
						main._remove_cache(c)
			if not (op.items as Dictionary).is_empty():
				main._add_cache(Vector3(float(op.x), 0, float(op.z)), (op.items as Dictionary).duplicate(), int(op.pid), int(op.owner))
		"pack_take":
			var pack := main._pack(int(op.pid))
			if pack != null:
				main._remove_cache(pack)
			if mine:
				main.player.inventory = Inventory.merge(main.player.inventory, op.items)
				if pack == null or main._is_mine(pack):
					main._recovered(op.items)
				else:
					main.hud.message("Picked up a dropped pack: %s." % main._items_text(op.items))
				main._refresh_craft()
		"pack_steal":
			var pack := main._pack(int(op.pid))
			if pack == null:
				return
			pack.items = Inventory.pay(pack.items, Storage.clamp_to(op.items, pack.items))
			if main._is_mine(pack):
				for id: String in op.items:
					main.hud.message("A %s is making off with your %s." % [Creatures.DEFS[op.thief].name, Items.display_name(id)])
			if pack.items.is_empty():
				main._remove_cache(pack)
		"station":
			main._add_station(op.kind, Vector3(float(op.x), 0, float(op.z)), float(op.yaw))
			if mine:
				main.hud.message("Placed the %s" % op.kind)
				main._refresh_craft()
		"take":
			var m := main._machine_at(op.key)
			if not m.is_empty():
				var slot := Factory.take_slot(m.kind)
				m[slot] = Inventory.pay(m[slot], op.items) if Inventory.can_afford(m[slot], op.items) else {}
			if mine:
				main.player.inventory = Inventory.merge(main.player.inventory, op.items)
				main.hud.message("Took everything from the %s." % (VoidBuild.PIECES[main.base.pieces[op.key].kind].name as String).to_lower())
		"draw":
			var m := main._machine_at(op.key)
			if not m.is_empty():
				var held: Dictionary = m.input
				m.input = Inventory.pay(held, Storage.clamp_to(op.items, held))
			if mine:
				main.player.inventory = Inventory.merge(main.player.inventory, op.items)
				main._fetched(int(op.fetch))
		"store":
			var m := main._machine_at(op.key)
			if not m.is_empty():
				m.input = Inventory.merge(m.input, op.items)
			if mine:
				# shortcut: the pack pays when the change comes back, so a guest who spends an item in that
				# instant stores it and keeps it; holding it aside on send would lose it if the host refused.
				main.player.inventory = Inventory.pay(main.player.inventory, Storage.clamp_to(op.items, main.player.inventory))
				main.hud.message("Stored %s." % main._items_text(op.items))
				main._refresh_craft()
		"recipe":
			var m := main._machine_at(op.key)
			if not m.is_empty():
				if mine:
					main.player.inventory = Inventory.merge(main.player.inventory, m.input)
				m.input = {}
				m.progress = 0.0
				m.recipe = op.recipe
			main.base.pieces[op.key]["recipe"] = op.recipe
		"dest":
			main.base.pieces[op.key]["dest"] = op.dest
		"knock", "wear":
			if main.base.pieces.has(op.key):
				main.base.set_offline(op.key, true)
		"repair":
			if main.base.pieces.has(op.key):
				main.base.set_offline(op.key, false)
		"filter":
			main.base.pieces[op.key]["filter"] = op.filter
			var m := main._machine_at(op.key)
			if not m.is_empty():
				m.filter = op.filter
		"hit":
			var c := main._creature(int(op.cid))
			if c != null and not c.puppet:
				c.last_hit_by = int(op.by)
				var by: Vector3 = main.player.global_position if int(op.by) == main.multiplayer.get_unique_id() or Net.role == Net.Role.OFFLINE else (Net.others.get(int(op.by), {}) as Dictionary).get("pos", c.global_position)
				c.take_hit(float(op.damage), by, float(op.stagger))
				# Someone else's blow: the striker drew their own spray; draw it here too.
				if int(op.by) != main.multiplayer.get_unique_id() and Net.role != Net.Role.OFFLINE:
					main._blow_fx(c, float(op.stagger) > 1.0, by)
		"stun":
			var c := main._creature(int(op.cid))
			if c != null and not c.puppet:
				c.stun(VoidCombat.PARRY_STUN)
		"summon":
			# Every copy sees the rite; the host (or a lone player) brings the boss up at its end.
			main.begin_rite(op.boss)
		"loot":
			if mine:
				main._loot(op.kind)
		"kill_credit":
			# v14 Q3: a kill you helped with, made on the host's copy, counts in your journal.
			if (op.peers as Array).has(main.multiplayer.get_unique_id()) and Creatures.DEFS.has(op.kind):
				Journal.kill(main.save.stats, op.kind, Bosses.DEFS.has(op.kind))
		"ship_place":
			var cell := Vector3i(int(op.cell[0]), int(op.cell[1]), int(op.cell[2]))
			var sb := main._ship(int(op.sid))
			if sb == null:
				sb = ShipBody.new()
				sb.sid = int(op.sid)
				sb.remote = Net.is_guest()
				sb.builder = int(op.get("builder", 0))
				sb.position = op.at
				sb.rotation.y = float(op.yaw)
				sb.ship.large = op.get("large", false)
				sb.ship.add(cell, op.kind, int(op.dir))
				main._add_ship(sb)
			elif not sb.ship.blocks.has(cell):
				sb.add_block(cell, op.kind, int(op.dir))
		"ship_unplace":
			var sb := main._ship(int(op.sid))
			var cell := Vector3i(int(op.cell[0]), int(op.cell[1]), int(op.cell[2]))
			if sb != null and sb.ship.blocks.has(cell):
				sb.remove_block(cell)
				if sb.ship.blocks.is_empty():
					main._drop_ship(sb)
		"ship_hit":
			# Only the world's authority wears blocks down; a guest's copy hears the outcome as ship_set.
			var sb := main._ship(int(op.sid))
			if sb != null and not sb.remote:
				var cell := Vector3i(int(op.cell[0]), int(op.cell[1]), int(op.cell[2]))
				main._grinder = int(op.by)
				if sb.damage(cell, float(op.damage)):
					var refund := {"op": "refund", "items": main.cost_of(sb.ship.block_cost(op.get("kind", "armor"))), "by": int(op.by), "kind": op.get("kind", "armor")}
					main.apply_op(refund)
					Net.broadcast_op(refund)
				main._grinder = 0
		"refund":
			if mine:
				main.player.inventory = Inventory.merge(main.player.inventory, op.items)
				main.hud.message("Ground down the %s." % Ship.BLOCKS.get(op.kind, {"name": "block"}).name)
		"ship_set":
			var sb := main._ship(int(op.sid))
			if sb == null:
				sb = ShipBody.new()
				sb.sid = int(op.sid)
				sb.remote = Net.is_guest()
				sb.transform = op.transform
				sb.ship.large = op.get("large", false)
				for b: Array in op.blocks:
					sb.ship.add(Vector3i(b[0], b[1], b[2]), b[3], b[4])
				main._add_ship(sb)
			elif sb.remote:
				sb.set_blocks(op.blocks)
		"hold_stow":
			var sb := main._ship(int(op.sid))
			var from_pack: bool = op.get("from_pack", false)
			var put := Ship.stow(sb.hold, op.items, sb.ship.hold_capacity()) if sb != null else {"stowed": {}, "left": op.items}
			if sb != null:
				sb.hold = put.hold
			if mine:
				if from_pack:
					main.player.inventory = Inventory.pay(main.player.inventory, Storage.clamp_to(put.stowed, main.player.inventory))
					main._refresh_craft()
				else:
					# Drilled with the hold full: the rest comes in through the cockpit hatch.
					main.player.inventory = Inventory.merge(main.player.inventory, put.left)
				var room := "" if sb == null else " Hold %d / %d." % [Ship.held(sb.hold), sb.ship.hold_capacity()]
				if not put.stowed.is_empty():
					main.hud.message("Into the hold: %s.%s" % [main._items_text(put.stowed), room])
				elif from_pack:
					main.hud.message("The hold is full.%s" % room)
				else:
					main.hud.message("The hold is full: %s into your pack." % main._items_text(put.left))
		"ship_weld":
			# Wear lives on the world authority's copy, so the weld happens there; the plates come from the
			# welder's pack, sent along with the change.
			var sb := main._ship(int(op.sid))
			var cell := Vector3i(int(op.cell[0]), int(op.cell[1]), int(op.cell[2]))
			if sb != null and not sb.remote and sb.wear.has(cell):
				var mended := minf(float(sb.wear[cell]), float(op.get("plates", 0)) * Ship.WELD_PER_PLATE)
				sb.wear[cell] = float(sb.wear[cell]) - mended
				if sb.wear[cell] <= 0.0:
					sb.wear.erase(cell)
				sb.call("_show_wear", cell)
			if mine:
				main.player.inventory = Inventory.pay(main.player.inventory, Storage.clamp_to({"plate": int(op.get("plates", 0))}, main.player.inventory))
				main.hud.message("Welded the block with %d plate%s." % [int(op.get("plates", 0)), "" if int(op.get("plates", 0)) == 1 else "s"])
				main._refresh_craft()
		"hold_take":
			var sb := main._ship(int(op.sid))
			if sb != null:
				sb.hold = Inventory.pay(sb.hold, Storage.clamp_to(op.items, sb.hold))
			if mine:
				main.player.inventory = Inventory.merge(main.player.inventory, op.items)
				main.hud.message("Took %s from the hold." % main._items_text(op.items) if not (op.items as Dictionary).is_empty() else "The hold is empty.")
				main._refresh_craft()
		"refine":
			var sb := main._ship(int(op.sid))
			if sb != null:
				sb.hold = Ship.refine(sb.hold, int(op.batches))
		"tank_feed":
			# A station unpacks a cell into its hydrogen tank and a canister into its air, on every copy.
			var sb := main._ship(int(op.sid))
			if sb != null:
				var used := Storage.clamp_to({"hydrogen_cell": int(op.cells), "oxygen_canister": int(op.canisters)}, sb.hold)
				sb.hold = Inventory.pay(sb.hold, used)
				sb.h2 = minf(sb.ship.h2_capacity(), sb.h2 + int(used.get("hydrogen_cell", 0)) * Main.HYDROGEN_PER_CELL)
				sb.tank = minf(sb.ship.air_capacity(), sb.tank + int(used.get("oxygen_canister", 0)) * Expedition.CANISTER_AIR)
		"hold_spend":
			var sb := main._ship(int(op.sid))
			if sb != null:
				sb.hold = Inventory.pay(sb.hold, Storage.clamp_to(op.items, sb.hold))
		"assemble":
			var sb := main._ship(int(op.sid))
			if sb != null:
				sb.hold = Ship.assemble(sb.hold, str(op.recipe), int(op.batches))
		"assembly":
			var sb := main._ship(int(op.sid))
			if sb != null:
				sb.assembly = Ship.toggle_assembly(sb.assembly, str(op.recipe))
				sb.assemble_timer = 0.0
				if mine:
					var names := PackedStringArray()
					for r in Ship.assembly_queue(sb.assembly):
						names.append(Items.display_name(r))
					main.hud.message("The station assembler makes, in turn: %s." % ", ".join(names) if not names.is_empty() else "The station assembler stopped.")
		"refuel":
			# Hydrogen cells from the loader's pack into the tanks, on every copy (the host's goes out with the ship sync).
			var sb := main._ship(int(op.sid))
			var cells := int(op.cells)
			if sb != null:
				cells = mini(cells, maxi(0, floori((sb.ship.h2_capacity() - sb.h2) / Main.HYDROGEN_PER_CELL)))
				sb.h2 += cells * Main.HYDROGEN_PER_CELL
			if mine:
				main.player.inventory = Inventory.pay(main.player.inventory, Storage.clamp_to({"hydrogen_cell": cells}, main.player.inventory))
				main.hud.message("Loaded %d hydrogen cells." % cells)
				main._refresh_craft()
		"air_draw":
			# A guest breathing from a rover's tank: the rider's own copy already took it.
			var sb := main._ship(int(op.sid))
			if sb != null and not mine:
				sb.tank = maxf(0.0, sb.tank - float(op.air))
		"station_load":
			var sb := main._ship(int(op.sid))
			var port := main._ship(int(op.port))
			if sb != null and port != null and op.get("moved") is Dictionary:
				var moved := Storage.clamp_to(op.moved, port.hold)
				port.hold = Inventory.pay(port.hold, moved)
				sb.hold = Inventory.merge(sb.hold, moved)
				if mine:
					main.hud.message("Loaded %s from the station. Hold %d / %d." % [main._items_text(moved), Ship.held(sb.hold), sb.ship.hold_capacity()] if not moved.is_empty() else "Nothing loaded: the hold is full or the station has none.")
		"station_unload":
			var sb := main._ship(int(op.sid))
			var port := main._ship(int(op.port))
			if sb != null and port != null and op.get("moved") is Dictionary:
				var moved := Storage.clamp_to(op.moved, sb.hold)
				sb.hold = Inventory.pay(sb.hold, moved)
				port.hold = Inventory.merge(port.hold, moved)
				if mine:
					main.hud.message("Unloaded %s into the station. Station %d / %d." % [main._items_text(moved), Ship.held(port.hold), port.ship.hold_capacity()] if not moved.is_empty() else "Nothing unloaded: the station is full or the hold has none.")
		"ship_gone":
			var sb := main._ship(int(op.sid))
			if sb != null:
				main._drop_ship(sb)
		"board":
			var sb := main._ship(int(op.sid))
			if sb != null:
				sb.pilot_peer = int(op.by)
				if not sb.remote:
					sb.piloted = true
				if mine:
					main.player.board(sb)
					main.hud.message("Flying: WASD, Space up, Shift down, mouse steers, E to leave.%s" % (" Its drills grind what they touch into the hold." if sb.ship.has("ship_drill") else ""))
		"unboard":
			var sb := main._ship(int(op.sid))
			if sb != null:
				sb.pilot_peer = 0
				if not sb.remote:
					sb.piloted = false
					sb.move_input = Vector3.ZERO
					sb.turn_input = Vector2.ZERO
				if mine and main.player.piloting == sb:
					main.player.leave_ship()
		"dock":
			var sb := main._ship(int(op.sid))
			var port := main._ship(int(op.get("port", -1)))
			# At a station's port the hold goes into its cargo, on every copy alike.
			if sb != null and port != null and op.get("moved") is Dictionary:
				var moved := Storage.clamp_to(op.moved, sb.hold)
				sb.hold = Inventory.pay(sb.hold, moved)
				port.hold = Inventory.merge(port.hold, moved)
			# Joints live where the physics runs: on the world's authority.
			if sb == null or sb.remote:
				return
			var at := main._dock_of(sb)
			if at >= 0:
				var d: Dictionary = main._docks[at]
				(d.joint as Node).queue_free()
				main._docks.remove_at(at)
				if mine:
					main.hud.message("Undocked.")
				return
			var other := port if port != null else main._dock_partner(sb)
			if other == null:
				return
			var joint := Generic6DOFJoint3D.new()
			main.add_child(joint)
			joint.global_position = (sb.global_position + other.global_position) * 0.5
			joint.node_a = joint.get_path_to(sb)
			joint.node_b = joint.get_path_to(other)
			main._docks.append({"a": sb, "b": other, "joint": joint})
			main.audio.play("clunk", joint.global_position, 2.0)
			if port != null:
				# At a station's port the tanks fill from the station's, air as well as hydrogen.
				var got := main._dock_supply(sb, port)
				sb.h2 = got.ship.h2
				port.h2 = got.station.h2
				if got.air > 0.0:
					sb.tank = got.ship.air
					port.tank = got.station.air
				if mine:
					var moved: Dictionary = op.get("moved", {})
					main.hud.message("Docked at the station%s%s. R undocks." % ["; unloaded %s into its cargo" % main._items_text(moved) if not moved.is_empty() else "",
						"; took %d hydrogen and %d oxygen" % [int(got.h2), int(got.air)] if got.h2 > 0.0 or got.air > 0.0 else ""])
				return
			# Docked, the pilot's tanks fill from the other ship's.
			var h2 := minf(other.h2, sb.ship.h2_capacity() - sb.h2)
			if h2 > 0.0:
				other.h2 -= h2
				sb.h2 += h2
			if mine:
				main.hud.message("Docked%s. R undocks." % ("; took %d hydrogen" % int(h2) if h2 > 0.0 else ""))
		"plant":
			if not main.base.pieces[op.key].has("crop"):
				main.base.set_crop(op.key, op.crop, float(op.since))
		"harvest":
			var bp: Dictionary = main.base.pieces[op.key]
			if not bp.has("crop"):
				return
			var got := Farm.harvest(bp.crop, op.key, bp.since)
			main.base.set_crop(op.key, "", 0.0)
			if mine:
				main.player.inventory = Inventory.merge(main.player.inventory, got)
				main.hud.message("Harvested %s." % main._items_text(got))
		"buy":
			main.save.credits = maxi(0, main.save.credits - int(Sink.SHOP[op.item]))
			if mine:
				main.player.inventory = Inventory.add(main.player.inventory, op.item, 1)
				main.hud.message("Bought %s; %d credits left." % [Items.display_name(op.item), main.save.credits])
				main.audio.play("chime", main.player.global_position)
		"beacon_deliver":
			var items := Storage.clamp_to(op.items, Milestones.remaining(main.save.beacon, main.save.beacon_paid, main.ladder(Beacon.PHASES)))
			if int(op.get("phase", -1)) != main.save.beacon or items.is_empty():
				return
			var st := Milestones.deliver(main.save.beacon, main.save.beacon_paid, items, main.ladder(Beacon.PHASES))
			main.save.beacon_paid = st.paid
			if int(st.done) > main.save.beacon:
				main.save.beacon = st.done
				main.base.beacon_phase = main.save.beacon
				if Beacon.lit(main.save.beacon):
					main.hud.message("The Beacon is lit.")
				else:
					main.hud.message("Beacon phase %d, %s, built. Next: %s." % [main.save.beacon, Beacon.PHASES[main.save.beacon - 1].name, Beacon.PHASES[main.save.beacon].name])
				main.audio.play("chime", main.player.global_position)
				main.audio.ui("ui_milestone")
			elif mine:
				main.hud.message("Handed in %s. Still needed: %s." % [main._items_text(items), main._items_text(Milestones.remaining(main.save.beacon, main.save.beacon_paid, main.ladder(Beacon.PHASES)))])
		"deliver":
			var items := Storage.clamp_to(op.items, Milestones.remaining(main.save.milestone, main.save.milestone_paid, main.ladder()))
			if int(op.get("tier", -1)) != main.save.milestone or items.is_empty():
				return
			var st := Milestones.deliver(main.save.milestone, main.save.milestone_paid, items, main.ladder())
			main.save.milestone_paid = st.paid
			if int(st.done) > main.save.milestone:
				main.save.milestone = st.done
				var tier: Dictionary = Milestones.TIERS[main.save.milestone - 1]
				main.hud.message("Milestone %d, %s, done: %s can be built." % [main.save.milestone, tier.name, ", ".join(Milestones.opens(tier))])
				main.audio.play("chime", main.player.global_position)
				main.audio.ui("ui_milestone")
			elif mine:
				main.hud.message("Handed in %s. Still needed: %s." % [main._items_text(items), main._items_text(Milestones.remaining(main.save.milestone, main.save.milestone_paid, main.ladder()))])
		"loot_point":
			if main.save.looted.has(op.id):
				return
			main.save.looted.append(op.id)
			main.points.mark_searched(op.id)
			if mine:
				var found := Points.loot(op.id, op.kind)
				main.player.inventory = Inventory.merge(main.player.inventory, found)
				var note := main.points.note_of(op.id)
				if note != "" and not main.save.logs.has(note):
					main.save.logs.append(note)
					main.hud.message("%s: %s, and a field note: \"%s\" (L to read)." % [Points.label(op.kind), main._items_text(found), HolderLogs.NOTES[note][1]])
				else:
					main.hud.message("%s: %s." % [Points.label(op.kind), main._items_text(found)])
				if op.kind == "survey_tower":
					var tower: Dictionary = main.points.points.filter(func(p: Dictionary) -> bool: return p.id == op.id)[0]
					Explore.reveal(main.explored, tower.x, tower.z, Points.SURVEY_REACH)
					main.hud.message("Survey tower: %s, and its maps put the land for %d m round it on yours (M)." % [main._items_text(found), int(Points.SURVEY_REACH)])
				main.audio.play("chime", main.player.global_position, -8.0)
		"loot_vault":
			if main.save.looted.has(op.id):
				return
			main.save.looted.append(op.id)
			main.vault_field.searched(op.id)
			if mine:
				var found := Vaults.loot(op.id)
				main.player.inventory = Inventory.merge(main.player.inventory, found)
				main.hud.message("The Holders' locker: %s." % main._items_text(found))
				main.audio.play("chime", main.player.global_position, -8.0)
		"loot_wreck":
			if main.save.looted.has(op.id):
				return
			main.save.looted.append(op.id)
			(main.wrecks[op.id].node as Wreck).searched()
			if mine:
				main.player.inventory = Inventory.merge(main.player.inventory, Wrecks.salvage(op.id))
				var log_id: String = main.wrecks[op.id].log
				if log_id != "" and not main.save.logs.has(log_id):
					main.save.logs.append(log_id)
					main.hud.message("Salvage, and a log: \"%s\" (L to read)." % HolderLogs.LOGS[log_id][1])
				else:
					main.hud.message("Salvaged the wreck.")
		"slay_guard":
			if not main.save.looted.has(op.id):
				main.save.looted.append(op.id)
		"defeated":
			main.defeated[op.boss] = true
			if main.altars.has(op.boss):
				(main.altars[op.boss] as Altar).quiet()
