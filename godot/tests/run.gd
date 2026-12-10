## Runs every tests/test_*.gd: `godot --headless --script res://tests/run.gd`. Exits 1 on any failure.
extends SceneTree


## Counts script errors: a test that hits one stops midway, and without this it would still pass.
class ScriptErrors extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			count += 1

	func _log_message(_message: String, _error: bool) -> void:
		pass


## v14 C2: in _initialize, not _init: run from _init, before the main loop was up, a test reaching a script
## that names the Controls autoload logged "Compile Error: Identifier not found: Controls" (the first such
## test's file "failed to load", though a later load ran its tests).
func _initialize() -> void:
	var errors := ScriptErrors.new()
	OS.add_logger(errors)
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
			var before := errors.count
			case.call(name)
			if errors.count > before:
				case.failures.append("raised a script error (see above) and stopped midway")
			if case.failures.is_empty():
				passed += 1
			else:
				failed += 1
				for f in case.failures:
					printerr("FAIL %s.%s: %s" % [file.get_basename(), name, f])
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
