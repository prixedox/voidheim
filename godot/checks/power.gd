## Power in the real game: a fuel generator loaded by hand from the pack burns hydrogen cells and powers
## the grid at night; the production panel lists it as a maker and the smelter as a user; a geothermal
## generator can only stand by a sulphur crust.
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
	(main.get("sky") as SkyCycle).time = 0.0
	var c := VoidBuild.cell_of(player.global_position + Vector3(4, 0, 0))
	var key := "fac:%d:%d" % [c.x, c.y]
	base.place(key, "fuel_generator", base.level_for(key, main.call("_cell_ground", key)), {"dir": 0})
	main.call("_factory_add", key, base.pieces[key])
	var sk := "fac:%d:%d" % [c.x + 2, c.y]
	base.place(sk, "smelter_m", base.level_for(sk, main.call("_cell_ground", sk)), {"dir": 0, "recipe": "iron_ingot"})
	main.call("_factory_add", sk, base.pieces[sk])
	player.inventory = {"hydrogen_cell": 3}
	main.call("_use_generator", key, factory.machines[Vector2i(c.x, c.y)])
	await tree.create_timer(1.5).timeout
	if Inventory.count(player.inventory, "hydrogen_cell") != 0:
		return "loading the generator left %s in the pack" % [player.inventory]
	if float(main.get("_supplied")) < 59.0:
		return "the loaded generator makes %s kW at night" % main.get("_supplied")
	if float(main.get("power_share")) < 1.0:
		return "the smelter is short of power with a burning generator"
	var panel: Node = main.get("production")
	panel.call("show_rates", {}, main.get("_supplied"), main.get("_demanded"), 0.0, 0.0, main.get("_makers"), main.get("_users"))
	var text: String = (panel.get("_text") as Label).text
	if not text.contains("Fuel Generator") or not text.contains("Smelter"):
		return "the panel doesn't list makers and users:\n%s" % text
	# Geothermal: refused away from sulphur, fine beside it.
	var vent := Vector2.INF
	for cx in range(-10, 10):
		for cz in range(-10, 10):
			for n: Dictionary in Nodes.in_cell(gen, cx, cz):
				if n.kind == "sulphur" and vent == Vector2.INF:
					vent = Vector2(n.x + 2.0, n.z)
	if vent == Vector2.INF:
		return "no sulphur crust near the landing"
	if not main.call("_vent_near", vent):
		return "a spot 2 m from a sulphur crust isn't a vent"
	return ""
