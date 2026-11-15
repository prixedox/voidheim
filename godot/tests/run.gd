## Runs every tests/test_*.gd: `godot --headless --script res://tests/run.gd`. Exits 1 on any failure.
extends SceneTree


func _init() -> void:
	var failed := 0
	var passed := 0
	var files := DirAccess.get_files_at("res://tests")
	for file in files:
		if not file.begins_with("test_") or not file.ends_with(".gd"):
			continue
		var script := load("res://tests/" + file) as GDScript
		# A file that doesn't parse runs no tests; it must fail the run, not vanish from the count.
		if script == null or not script.can_instantiate():
			failed += 1
			printerr("FAIL %s: does not load" % file)
			continue
		for method in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			var case: TestCase = script.new()
			case.call(name)
			if case.failures.is_empty():
				passed += 1
			else:
				failed += 1
				for f in case.failures:
					printerr("FAIL %s.%s: %s" % [file.get_basename(), name, f])
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
