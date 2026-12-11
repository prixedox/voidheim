## v14 J2: a menu or an Audio freed without ever being in the tree (the menu hands straight on to a world in
## checks, captures, --host and --join) frees the parts it made up front, leaving no objects behind.
extends TestCase

const MENU := preload("res://game/menu.gd")
const AUDIO := preload("res://game/audio.gd")


func _left_over(make: Callable) -> int:
	# Once first, for what a script sets up the first time it is used (its statics), which stays.
	(make.call() as Node).free()
	var before := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var n: Node = make.call()
	n.free()
	return int(Performance.get_monitor(Performance.OBJECT_COUNT)) - before


func test_an_audio_never_shown_leaves_nothing() -> void:
	var left := _left_over(func() -> Node: return AUDIO.new())
	check(left <= 0, "an Audio freed unshown left %d objects" % left)


func test_a_menu_never_shown_leaves_nothing() -> void:
	var left := _left_over(func() -> Node: return MENU.new())
	check(left <= 0, "a title menu freed unshown left %d objects" % left)
