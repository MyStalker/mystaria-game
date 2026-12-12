extends TestCase
## Every script under features/crafting/ compiles. Catches a broken minigame or screen that no
## other test happens to load.

const ROOT := "res://features/crafting/"


func test_every_crafting_script_compiles() -> void:
	var bad: Array[String] = []
	var dirs: Array[String] = [ROOT]
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for entry in ResourceLoader.list_directory(dir):
			if entry.ends_with("/"):
				dirs.append(dir + entry)
			elif entry.ends_with(".gd"):
				var script := load(dir + entry) as GDScript
				if script == null or not script.can_instantiate():
					bad.append(dir + entry)
	check_eq(bad, [] as Array[String], "scripts that do not compile")
