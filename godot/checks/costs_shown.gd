## Costs shown are the costs taken (v14 N1): on a world that costs more (Hard's 1.25), the build picker and
## the craft panel list Main.cost_of's scaled counts, not Standard's, and a craft takes what was listed.
extends RefCounted


func run(main: Node) -> String:
	var tree := main.get_tree()
	var m := main as Main
	for i in 120:
		await tree.process_frame
	m.save.tuning["costs"] = 1.25
	if not is_equal_approx(float(m.tune().costs), 1.25):
		return "the world's tuning didn't take: costs %s" % m.tune().costs
	# The build picker, on the page with the wall.
	m.build_mode = true
	m.set("_build_kind", "wall")
	m.call("_show_build_hint")
	var hint: String = (m.hud.get("_hint") as Label).text
	var wall := m.cost_of(VoidBuild.PIECES.wall.cost)
	var want := "Wall  (%d %s)" % [wall.stone, Items.display_name("stone")]
	if not hint.contains(want):
		return "the build picker doesn't list '%s': %s" % [want, hint.left(200)]
	m.build_mode = false
	m.call("_show_build_hint")
	# The craft panel: the galley kit's needs, scaled.
	var takes := m.cost_of(Recipes.DEFS.galley_kit.in)
	var needs: PackedStringArray = []
	for item: String in takes:
		needs.append("%d %s" % [takes[item], Items.display_name(item)])
	var line := ", ".join(needs)
	if not m.craft.visible:
		m.craft.toggle()
	m.call("_refresh_craft")
	var found := false
	for l: Label in m.craft.find_children("*", "Label", true, false):
		if l.text.begins_with(line):
			found = true
	m.craft.toggle()
	if not found:
		return "the craft panel doesn't list the galley kit as '%s'" % line
	print("costs shown on Hard: '%s', galley kit '%s'" % [want, line])
	return ""
