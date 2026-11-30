extends TestCase


## A belt line running east from cell 10,20 into a chest, a floor with a wall on its -z edge beside it.
func _base() -> Dictionary:
	return {
		"fac:10:20": {"kind": "belt", "y": 1.05, "dir": 1},
		"fac:11:20": {"kind": "belt", "y": 1.05, "dir": 1},
		"fac:12:20": {"kind": "chest", "y": 1.05, "dir": 1},
		"cell:10:21": {"kind": "floor", "y": 1.3},
		"h:10:21": {"kind": "wall", "y": 1.3},
		"fac:13:20": {"kind": "miner", "y": 1.05, "dir": 0, "ore": "iron"},
		"fac:30:30": {"kind": "belt", "y": 0.5, "dir": 2},
	}


func test_a_copy_takes_what_lies_inside_relative_to_its_corner() -> void:
	var bp := Blueprint.copy(_base(), Vector2i(12, 21), Vector2i(10, 20))
	check(bp.size() == 5, "copied %d pieces: %s" % [bp.size(), bp.keys()])
	check(bp.has("fac:0:0") and bp.has("fac:2:0") and bp.has("cell:0:1") and bp.has("h:0:1"), "keys %s" % [bp.keys()])
	check(not bp.has("fac:3:0"), "took the miner outside the corners")
	check_near(float(bp["fac:0:0"].y), 0.0, 0.001, "the lowest piece isn't at 0")
	check_near(float(bp["cell:0:1"].y), 0.25, 0.001, "heights not kept relative")
	var miner := Blueprint.copy(_base(), Vector2i(13, 20), Vector2i(13, 20))
	check(not miner["fac:0:0"].has("ore"), "a miner's deposit was copied")


func test_turning_moves_cells_edges_and_facings_together() -> void:
	var bp := Blueprint.copy(_base(), Vector2i(10, 20), Vector2i(12, 21))
	var once := Blueprint.rotated(bp, 1)
	# East-running belts at x 0..2, z 0 run south at x -1, z 0..2.
	for z in 3:
		check(once.has("fac:-1:%d" % z), "no turned belt at -1, %d: %s" % [z, once.keys()])
	check(int(once["fac:-1:0"].dir) == 2, "an east belt turned to face %d, not south" % int(once["fac:-1:0"].dir))
	# The floor at 0,1 goes to -2,0 and its -z wall onto that cell's +x edge.
	check(once.has("cell:-2:0") and once.has("v:-1:0"), "floor or wall misplaced: %s" % [once.keys()])
	check(Blueprint.rotated(bp, 4) == bp, "four quarter turns didn't come back round")
	check(Blueprint.rotated(bp, -1) == Blueprint.rotated(bp, 3), "a turn back isn't three on")


func test_placing_moves_it_and_the_cost_adds_up() -> void:
	var bp := Blueprint.copy(_base(), Vector2i(10, 20), Vector2i(12, 20))
	var there := Blueprint.placed(bp, Vector2i(-4, 7))
	check(there.has("fac:-4:7") and there.has("fac:-2:7"), "placed at %s" % [there.keys()])
	var belt: Dictionary = VoidBuild.PIECES.belt.cost
	var chest: Dictionary = VoidBuild.PIECES.chest.cost
	# The wall on the row's far edge comes too: a copy takes the edges round its cells.
	var wall: Dictionary = VoidBuild.PIECES.wall.cost
	check(Blueprint.cost(bp) == Inventory.merge(Inventory.merge(Inventory.merge(belt, belt), chest), wall), "cost %s" % [Blueprint.cost(bp)])


## Pieces on an upper storey keep their level through a copy, a turn and a placing.
func test_storeys_keep_their_level() -> void:
	var base := {"cell:0:0": {"kind": "floor", "y": 1.0}, "cell:0:0:1": {"kind": "floor", "y": 3.6}, "h:0:0:1": {"kind": "wall", "y": 3.6}, "stair:1:0": {"kind": "stairs", "y": 1.0, "dir": 0}}
	var bp := Blueprint.placed(Blueprint.rotated(Blueprint.copy(base, Vector2i(0, 0), Vector2i(1, 0)), 1), Vector2i(5, 5))
	check(bp.has("cell:4:5:1") and bp.has("v:5:5:1") and bp.has("cell:4:5"), "levels lost: %s" % [bp.keys()])
	check(bp.has("stair:4:6") and int(bp["stair:4:6"].dir) == 1, "stairs didn't turn with the copy: %s" % [bp])
