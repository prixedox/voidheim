extends TestCase


func test_every_kind_has_a_rendered_icon() -> void:
	for kind: String in ItemIcon.KIND_COLORS:
		var tex := ItemIcon.picture(kind)
		check(tex != null, "no rendered icon for %s (run tools/blender/item_icons.py)" % kind)
		if tex != null:
			check(tex.get_width() == 128 and tex.get_height() == 128, "%s icon is %dx%d" % [kind, tex.get_width(), tex.get_height()])
	check(ItemIcon.picture("no_such_kind") == null, "a picture for a kind that doesn't exist")


func test_every_item_has_a_kind_with_an_icon() -> void:
	for item: String in Items.DEFS:
		check(ItemIcon.picture(ItemIcon.kind_of(item)) != null, "%s has no icon" % item)
