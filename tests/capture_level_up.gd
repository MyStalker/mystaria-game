extends Node
## Screenshots of leveling up: the level-up notice, the Level Up page before spending, with a plan
## being previewed, and after Confirm. Needs a display (xvfb-run).
##   godot --path . --resolution 1920x1080 res://tests/capture_level_up.tscn -- --out=/tmp/lvl
## Saves <out>_notice.png, _before.png, _plan.png (+1 END, +1 Skill, a Mana Capacity rank and an
## Agility rank planned; mana selected), _after.png, _hero.png (the Hero page afterwards), and at
## level 5 _training_plan.png (Accuracy, two Health ranks and a Damage rank planned) and
## _training_after.png (after Confirm). Add
## --resolution 1280x720 for the small layout.

var out := "user://lvl"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	BountyLedger.reset_persistent()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(20)
	main.start_expedition(12345)
	await _frames(10)
	var ctx: WorldContext = main.world.context
	var hero := HeroSheet.get_persistent()
	# Reach level 2 the way a fight does (Progression.leveled_up), a little mana spent.
	hero.progression.award_contract(&"capture_level_up", CombatRules.xp_for_level(2) + 6)
	SurvivalFeature.persistent_stats.mana = 12.0
	SurvivalFeature.persistent_stats.changed.emit()
	await _frames(30)
	await _shot("notice")

	var window := ctx.hud.inventory_window
	ctx.hud.level_up_notice.open_button.pressed.emit()
	await _frames(10)
	await _shot("before")

	var page := window.level_up_page
	page.step("attr", &"end", 1)
	page.step("attr", &"skl", 1)
	page.step("train", HeroTraining.MANA_CAPACITY, 1)
	page.step("train", HeroTraining.AGILITY, 1)
	page.select(&"mana")
	await _frames(6)
	await _shot("plan")

	page.confirm_button.pressed.emit()
	page.select(&"agility")
	await _frames(6)
	await _shot("after")

	window.show_page(1)
	window.hero_page.select(&"mana")
	await _frames(6)
	await _shot("hero")

	# Level 5: Accuracy, two Health ranks and a Damage rank planned (6 TP), damage selected.
	hero.progression.award_contract(&"capture_level_up_5", CombatRules.xp_for_level(5) - hero.progression.xp)
	await _frames(10)
	window.open_level_up()
	await _frames(6)
	page.step("train", HeroTraining.ACCURACY, 1)
	page.step("train", HeroTraining.HP, 2)
	page.step("train", HeroTraining.DAMAGE, 1)
	page.select(&"damage")
	await _frames(6)
	await _shot("training_plan")
	page.confirm_button.pressed.emit()
	page.select(&"health")
	await _frames(6)
	await _shot("training_after")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s_%s.png" % [out, tag])
	print("saved ", "%s_%s.png" % [out, tag])
