class_name TestCase
extends Node
## Base class for headless tests. Methods named test_* are run by tests/test_runner.gd; they may
## `await`. Use the check helpers; a test fails if any check fails.

var failures: PackedStringArray = []


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual != expected:
		failures.append("%s (expected %s, got %s)" % [message, str(expected), str(actual)])


func check_near(actual: float, expected: float, tolerance: float, message: String) -> void:
	if absf(actual - expected) > tolerance:
		failures.append("%s (expected %.3f ± %.3f, got %.3f)" % [message, expected, tolerance, actual])


func physics_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
