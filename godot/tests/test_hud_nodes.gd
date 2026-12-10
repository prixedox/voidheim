## v14 I1: the HUD makes the nodes it may never show only when it shows them: a node made up front and never
## put in the tree outlives its world (an orphan) with every world change.
extends TestCase

const HUD := preload("res://game/hud.gd")


func test_a_new_hud_makes_no_caption_column_or_module_line_up_front() -> void:
	var hud: Node = HUD.new()
	check(hud.get("_captions") == null, "the caption column was made before any caption")
	check(hud.get("_module") == null, "a module line was made before _ready makes its own")
	for c: Variant in hud.get_property_list():
		var v: Variant = hud.get((c as Dictionary).name)
		if v is Node and v != hud and (v as Node).get_parent() == null:
			(v as Node).free()
	hud.free()
