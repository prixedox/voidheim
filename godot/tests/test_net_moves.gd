extends TestCase

const NetScript := preload("res://tools/net.gd")


func test_well_formed_moves_pass() -> void:
	check(NetScript.valid_move(["swing", 3, 2, 0.0, 0.0]), "a combo chop is refused")
	check(NetScript.valid_move(["dodge", 9, 0, 0.6, -0.8]), "a dodge is refused")
	check(NetScript.valid_move(["", 0, 0, 0, 0]), "no move yet is refused")


func test_malformed_moves_are_refused() -> void:
	check(not NetScript.valid_move(["teleport", 1, 0, 0.0, 0.0]), "an unknown move passes")
	check(not NetScript.valid_move(["swing", 1, 7, 0.0, 0.0]), "a combo step past the chop passes")
	check(not NetScript.valid_move(["dodge", 1, 0, 50.0, 0.0]), "a dodge 50 long passes")
	check(not NetScript.valid_move(["swing", 1, 0]), "a short move passes")
	check(not NetScript.valid_move([1, "x", 0, 0.0, 0.0]), "wrong types pass")


func test_only_shields_strap_on() -> void:
	check(NetScript.valid_shield("") and NetScript.valid_shield("cobalt_shield"), "a shield or none is refused")
	check(not NetScript.valid_shield("iron_blade") and not NetScript.valid_shield("bogus"), "a non-shield straps on")
