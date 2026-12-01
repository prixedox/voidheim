## Gamepad focus for panels: which panel is open on top, the buttons a pad can reach in it, and putting
## focus on the first of them (or shutting the panel, for B). Static, so any screen (the title and pause
## menus too) can use it; the Controls autoload calls it whenever a panel is open and nothing has focus.
class_name PadFocus
extends RefCounted


## The open panels, topmost last: visible CanvasLayers below the scene that a player shuts (they have
## close() or toggle()), the HUD aside.
static func open_panels(tree: SceneTree) -> Array[CanvasLayer]:
	var out: Array[CanvasLayer] = []
	var stack: Array[Node] = [tree.root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for i in range(n.get_child_count() - 1, -1, -1):
			stack.append(n.get_child(i))
		if n is CanvasLayer and (n as CanvasLayer).visible and not n is Hud and (n.has_method("close") or n.has_method("toggle")):
			out.append(n as CanvasLayer)
	out.sort_custom(func(a: CanvasLayer, b: CanvasLayer) -> bool: return a.layer < b.layer)
	return out


## The buttons under `root` a pad can reach now, in reading order (top to bottom, left to right).
static func focusables(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for i in range(n.get_child_count() - 1, -1, -1):
			stack.append(n.get_child(i))
		if n is Control:
			var c := n as Control
			var kind_ok := c is BaseButton or c is LineEdit or (c is Range and not c is ScrollBar)
			if kind_ok and c.focus_mode != Control.FOCUS_NONE and c.is_visible_in_tree() and not (c is BaseButton and (c as BaseButton).disabled):
				out.append(c)
	out.sort_custom(func(a: Control, b: Control) -> bool:
		var pa := a.global_position
		var pb := b.global_position
		return pa.y < pb.y - 4.0 or (absf(pa.y - pb.y) <= 4.0 and pa.x < pb.x))
	return out


## Put focus on the first reachable button under `root`; whether there was one. Scroll containers above it
## follow the focus, so stepping down a long list keeps the button in view.
static func focus_first(root: Node) -> bool:
	var list := focusables(root)
	if list.is_empty():
		return false
	var c := list[0]
	var up := c.get_parent()
	while up != null and up != root:
		if up is ScrollContainer:
			(up as ScrollContainer).follow_focus = true
		up = up.get_parent()
	c.grab_focus()
	return true


## Focus the first button of the panel on top; whether one took it.
static func focus_top(tree: SceneTree) -> bool:
	var panels := open_panels(tree)
	for i in range(panels.size() - 1, -1, -1):
		if focus_first(panels[i]):
			return true
	return false


## Shut the panel on top, as its own key would; whether one was open.
static func close_top(tree: SceneTree) -> bool:
	var panels := open_panels(tree)
	if panels.is_empty():
		return false
	var top := panels[-1]
	if top.has_method("close"):
		top.call("close")
	elif top.get_method_argument_count("toggle") == 0:
		top.call("toggle")
	else:
		top.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return true
