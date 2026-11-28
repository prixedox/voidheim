## Farming in the real game: a planter outside a room with air won't take seeds; inside one, seeds plant,
## the crop grows with time and its look grows too, and when ripe E harvests crops and seeds.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var player: VoidPlayer = main.get("player")
	var base: Base = main.get("base")
	var sky: SkyCycle = main.get("sky")
	for i in 900:
		await tree.process_frame
		if player.process_mode != Node.PROCESS_MODE_DISABLED:
			break
	var c := VoidBuild.cell_of(player.global_position + Vector3(12, 0, 0))
	var y := base.level_for("cell:%d:%d" % [c.x, c.y], main.call("_cell_ground", "cell:%d:%d" % [c.x, c.y]))
	var outside := "device:%d:%d" % [c.x + 5, c.y]
	base.place("cell:%d:%d" % [c.x + 5, c.y], "floor", y)
	base.place(outside, "planter", y)
	player.inventory = Inventory.merge(player.inventory, {"lichen_spores": 2})
	main.call("_use_planter", outside)
	if (main.get("choices") as ChoicePanel).visible:
		return "a planter in the open offered to plant"
	for dx in 2:
		base.place("cell:%d:%d" % [c.x + dx, c.y], "floor", y)
		base.place("roof:%d:%d" % [c.x + dx, c.y], "roof", y)
		base.place("h:%d:%d" % [c.x + dx, c.y], "wall", y)
		base.place("h:%d:%d" % [c.x + dx, c.y + 1], "wall", y)
	base.place("v:%d:%d" % [c.x, c.y], "wall", y)
	base.place("v:%d:%d" % [c.x + 2, c.y], "wall", y)
	base.place("device:%d:%d" % [c.x + 1, c.y], "o2_generator", y)
	var key := "device:%d:%d" % [c.x, c.y]
	base.place(key, "planter", y)
	main.call("_use_planter", key)
	var panel: ChoicePanel = main.get("choices")
	if not panel.visible:
		return "a planter in an aired room offered no seeds"
	panel.picked.emit("plant:lichen_spores")
	panel.close()
	await tree.process_frame
	if base.pieces[key].get("crop", "") != "lichen" or Inventory.count(player.inventory, "lichen_spores") != 1:
		return "planting failed: %s, pack %s" % [base.pieces[key], player.inventory]
	await tree.create_timer(1.2).timeout
	var crop := (base.get("_nodes")[key] as Node3D).get_node_or_null("Crop") as Node3D
	if crop == null or crop.scale.x > 0.2:
		return "a fresh crop isn't small: %s" % [crop.scale if crop else null]
	main.call("_use_planter", key)
	if Inventory.count(player.inventory, "lichen") > 0:
		return "harvested an unripe crop"
	sky.time += float(Farm.CROPS.lichen.grow)
	await tree.create_timer(1.2).timeout
	if crop.scale.x < 0.95:
		return "a ripe crop still looks small: %s" % crop.scale
	main.call("_use_planter", key)
	await tree.process_frame
	if Inventory.count(player.inventory, "lichen") < 3 or base.pieces[key].has("crop"):
		return "harvest gave %s, planter %s" % [player.inventory, base.pieces[key]]
	return ""
