## Base for test scripts: every method named test_* runs once; check() records failures.
class_name TestCase
extends RefCounted

var failures: Array[String] = []


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_near(actual: float, expected: float, tolerance: float, message: String) -> void:
	check(absf(actual - expected) <= tolerance, "%s: expected %s ± %s, got %s" % [message, expected, tolerance, actual])
