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


## Checks that `control` is laid out natively for the 1920x1080 base: nothing between it and its
## canvas layer scales it up or down (the old 1280x720 screens were drawn scaled by 1.5). A
## UiScaleRoot is allowed, since it only applies the player's own UI scale setting.
func check_native_ui(control: Control, what: String) -> void:
	if control == null:
		failures.append("%s: no control to check" % what)
		return
	var n: Node = control.get_parent()
	while n != null:
		if n is CanvasLayer:
			if not (n as CanvasLayer).scale.is_equal_approx(Vector2.ONE):
				failures.append("%s: its canvas layer is scaled %s" % [what, str((n as CanvasLayer).scale)])
			return
		if n is Control and not (n is UiScaleRoot) and not (n as Control).scale.is_equal_approx(Vector2.ONE):
			failures.append("%s: %s above it is drawn scaled %s, not at the native 1080p layout" % [what, n.name, str((n as Control).scale)])
		n = n.get_parent()
