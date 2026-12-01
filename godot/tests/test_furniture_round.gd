extends TestCase

const ROUND := ["trophy_mount", "gear_rack", "map_table", "hydro_shelf", "relic_display", "aquarium"]


## The v11 furniture round: six device pieces in the build menu, each a comfort kind of its own, with
## costs made only of items that exist.
func test_new_pieces_are_furniture_with_comfort() -> void:
	for k: String in ROUND:
		check(VoidBuild.PIECES.has(k) and VoidBuild.PIECES[k].place == "device", "%s isn't a device piece" % k)
		check(VoidBuild.MENU.has(k), "%s isn't in the build menu" % k)
		check(Rest.KINDS.has(k), "%s adds no comfort" % k)
		for id: String in VoidBuild.PIECES[k].cost:
			check(Items.DEFS.has(id), "%s costs unknown item %s" % [k, id])
	var kinds := {}
	for k: String in ROUND:
		kinds[Rest.KINDS[k]] = true
	check(kinds.size() == ROUND.size(), "two of the round share a comfort kind")
	check(Rest.comfort(["bed"] + ROUND) == 2 + ROUND.size(), "a full room's comfort: %d" % Rest.comfort(["bed"] + ROUND))


## A hydroponic shelf grows crops like a planter, a little faster; a save keeps its crop.
func test_hydro_shelf_grows_crops() -> void:
	check(Farm.is_planter("planter") and Farm.is_planter("hydro_shelf") and not Farm.is_planter("table"), "planters wrong")
	var t := Farm.grow_time("lichen", "hydro_shelf")
	check(t < Farm.grow_time("lichen") and is_equal_approx(t, float(Farm.CROPS.lichen.grow) * Farm.HYDRO_GROW), "shelf grows in %s" % t)
	check(Farm.ripe("lichen", 0.0, t + 1.0, "hydro_shelf") and not Farm.ripe("lichen", 0.0, t + 1.0), "shelf ripens as slow as a planter")
	var s := SaveData.new()
	s.pieces = {"device:1:1": {"kind": "hydro_shelf", "y": 0.0, "crop": "lichen", "since": 10.0}}
	var back := SaveData.parse(s.to_json())
	check(back.error == "" and back.data.pieces["device:1:1"].crop == "lichen", "a shelf's crop didn't survive a save: %s" % [back])
