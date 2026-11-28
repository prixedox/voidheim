## The heavy industry tier in the real game: a foundry pours steel and a manufacturer builds a motor from
## what they hold, powered at noon, both drawn with their working parts; a Mk I miner can't stand by a
## tier-2 deposit that a Mk II miner digs.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var base: Base = main.get("base")
	var factory: Factory = main.get("factory")
	var gen: TerrainGen = main.get("terrain_gen")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var c := VoidBuild.cell_of(player.global_position + Vector3(6, 0, 0))
	var line := [["foundry", "steel", {"iron_ingot": 4, "meteor_iron": 2}], ["manufacturer", "motor", {"rotor": 1, "steel": 2, "wire": 6}]]
	for i in line.size():
		var key := "fac:%d:%d" % [c.x + i * 2, c.y]
		base.place(key, line[i][0], base.level_for(key, main.call("_cell_ground", key)), {"dir": 0, "recipe": line[i][1]})
		main.call("_factory_add", key, base.pieces[key])
		factory.machines[Vector2i(c.x + i * 2, c.y)].input = line[i][2]
	for i in 6:
		var pk := "fac:%d:%d" % [c.x + i, c.y + 3]
		base.place(pk, "solar_panel", base.level_for(pk, main.call("_cell_ground", pk)), {"dir": 0})
	(main.get("sky") as SkyCycle).time = SkyCycle.DAY_SECONDS * 0.5
	await tree.create_timer(9.0).timeout
	var made := Inventory.count(factory.machines[Vector2i(c.x, c.y)].output, "steel")
	if made < 2:
		return "the foundry poured %d steel from 4 ingots and 2 meteoric iron" % made
	if Inventory.count(factory.machines[Vector2i(c.x + 2, c.y)].output, "motor") != 1:
		return "the manufacturer holds %s" % [factory.machines[Vector2i(c.x + 2, c.y)]]
	if (base.get("_nodes")["fac:%d:%d" % [c.x + 2, c.y]] as Node).get_node_or_null("Spin") == null:
		return "the manufacturer has no tool head"
	# A tier-2 deposit within a few hundred metres: Mk I can't dig it, Mk II can.
	for cx in range(-12, 12):
		for cz in range(-12, 12):
			for n: Dictionary in Nodes.in_cell(gen, cx, cz):
				if n.kind in ["meteor", "cobalt"]:
					var at := Vector2(n.x + 2.0, n.z)
					if main.call("_ore_near", at, "miner") == Factory.ORE_OF[n.kind]:
						return "a Mk I miner digs %s" % n.kind
					if main.call("_ore_near", at, "miner_2") != Factory.ORE_OF[n.kind]:
						return "a Mk II miner can't dig %s beside it" % n.kind
					return ""
	return "no tier-2 deposit near the landing site to test the miners on"
