extends Node
## Screenshots of the smithing expansion foundations. Needs a display; on Linux use xvfb-run.
##   godot --path . res://tests/capture_expansion.tscn -- --out=/tmp/expansion
## Writes <out>_home.png (new recipes, unfinished work, test switches), <out>_projects.png (the
## Unfinished Projects tab with two put-down steps) and <out>_carving_tray.png
## (the carving minigame with the tool tray, one saw broken, and the C kit's visible sway).


func _ready() -> void:
	var out := "user://expansion"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
	CraftSettings.persist = false
	var session := CraftSession.standalone({"kit_grade": CraftGrade.C})
	for item in [[&"trufula_root", 4], [&"tungsten_ore", 4], [&"iron_ore", 7], [&"coal", 6]]:
		session.store.add(item[0], item[1])
	# Two unfinished components waiting at once.
	for recipe_id in [&"trufula_haft", &"adamantite_billets"]:
		var run := session.start_run(recipe_id)
		run.begin_manual()
		var r := CraftMinigameResult.new()
		r.suspended = true
		r.seconds = 20.0
		r.progress = 0.4 if recipe_id == &"trufula_haft" else 0.6
		r.stage = "Roughed out" if recipe_id == &"trufula_haft" else "Pressed once"
		run.finish_manual(r)
	var screen := CraftScreen.new()
	screen.session = session
	screen.closable = false
	add_child(screen)
	screen.selected_recipe = &"adamantite_billets"
	await _frames(3)
	screen._go_home()
	await _frames(4)
	_shot(out + "_home.png")
	screen.show_page(CraftScreen.Page.PROJECTS)
	await _frames(4)
	_shot(out + "_projects.png")
	screen.queue_free()

	var recipe := session.catalog.recipe(&"trufula_haft")
	session.workshop.wear.charge(&"boughsteel_carving_saw", CraftGrade.C, 0, 99999.0)
	session.workshop.wear.charge(&"boughsteel_carving_saw", CraftGrade.C, 1, 60.0)
	var ctx := session.build_context(recipe, recipe.step(&"carve"), [], CraftGrade.S, true)
	var def := CraftMinigames.find(&"carve")
	var game := def.scene.instantiate() as CraftMinigame
	add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.begin(ctx)
	await _frames(40)
	_shot(out + "_carving_tray.png")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Saved ", path)
