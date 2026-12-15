extends Node
## Headless test runner. Run from the project folder:
##   godot --headless --path . res://tests/test_runner.tscn
## Runs every res://tests/unit/test_*.gd. Exit code 0 = all passed. Pass `-- --filter=name` to
## run only files whose name contains `name`, and `--test=name` to run only test methods whose
## name contains `name` (for re-running one failed test).

const UNIT_DIR := "res://tests/unit/"


func _ready() -> void:
	# Older tests expect caves without wandering enemies; spawn tests switch this back on.
	CombatFeature.natural_spawns = false
	# Never read or write the player's saved hotbar layout and keys.
	HotbarState.persist = false
	AccessibilitySettings.persist = false
	FlowMode.persist = false
	# The pause menu autoload already read the player's file; start every run at the defaults.
	AccessibilitySettings.reset()
	var filter := ""
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--filter="):
			filter = arg.trim_prefix("--filter=")
		elif arg.begins_with("--test="):
			only = arg.trim_prefix("--test=")
	var files := Array(ResourceLoader.list_directory(UNIT_DIR)).filter(
		func(f: String) -> bool: return f.begins_with("test_") and f.ends_with(".gd") and (filter.is_empty() or f.contains(filter)))
	files.sort()
	print("Test files: ", files)
	var passed := 0
	var failed := 0
	for file: String in files:
		var script: GDScript = load(UNIT_DIR + file)
		if script == null or not script.can_instantiate():
			# A test file that does not compile must not count as passing.
			failed += 1
			print("  FAIL  %s :: the script did not compile" % file)
			continue
		for method in script.get_script_method_list():
			var name: String = method.name
			if not name.begins_with("test_") or (not only.is_empty() and not name.contains(only)):
				continue
			HotbarState.reset_persistent()
			FlowMode.reset()
			var test: TestCase = script.new()
			add_child(test)
			await test.call(name)
			if test.failures.is_empty():
				passed += 1
				print("  PASS  %s :: %s" % [file, name])
			else:
				failed += 1
				print("  FAIL  %s :: %s" % [file, name])
				for f in test.failures:
					print("        - " + f)
			test.queue_free()
			await get_tree().process_frame
	print("\n%d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)
