extends Node
## Screenshots of crafting. Needs a display; on Linux use xvfb-run.
##   godot --path . res://tests/capture_crafting.tscn -- --out=/tmp/crafting
## Writes <out>_world.png (the workshop beside home), <out>_home.png (recipe list and test
## switches), <out>_bar.png (step bar mid-run with a quality review), <out>_choice.png (a step
## with records to repeat and the transmute button), <out>_guide.png and <out>_standin.png.

const WORLD := preload("res://world/world.tscn")


func _ready() -> void:
	var out := "user://crafting"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	CraftSettings.persist = false
	CraftMinigames.force_stand_in = true
	CraftingFeature.reset_persistent()
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(SandboxMap.build(), &"sandbox")
	await _frames(3)
	var feature: CraftingFeature = world.features.get_node(^"Crafting")
	world.rascal.global_position = feature.props[1].global_position + Vector2(8, Grid.TILE_SIZE)
	world.camera.snap_to_target()
	await _frames(20)
	_shot(out + "_world.png")

	for item in [[&"iron_ore", 12], [&"coal", 6], [&"wooden_handle", 2]]:
		CraftItems.add(world.context.inventory, item[0], item[1])
	feature.open_screen()
	await _frames(4)
	_shot(out + "_home.png")

	var screen := feature.screen
	screen._start_run(&"boughsteel_pickaxe")
	await _play(screen, 1.0, 1.0)
	screen._enter_step()
	await _play(screen, 0.9, 0.85)
	screen._enter_step()
	await _play(screen, 0.75, 0.7)
	await _frames(4)
	_shot(out + "_bar.png")

	screen._enter_step()
	await _frames(2)
	screen._on_play()
	await _frames(4)
	_shot(out + "_standin.png")
	screen._open_guide()
	await _frames(4)
	_shot(out + "_guide.png")
	screen._close_guide()
	(screen._minigame as CraftStandInMinigame).speed_value = 1.0
	(screen._minigame as CraftStandInMinigame).precision_value = 1.0
	(screen._minigame as CraftStandInMinigame).submit()
	await _frames(3)
	screen._enter_step()
	await get_tree().create_timer(1.2).timeout
	await _frames(3)

	# A second pickaxe: the choice card now offers records, and transmutation once learned.
	screen._go_home()
	screen._set_transmutations(true)
	screen._start_run(&"boughsteel_pickaxe")
	await _frames(4)
	_shot(out + "_choice.png")
	get_tree().quit()


func _play(screen: CraftScreen, speed: float, precision: float) -> void:
	screen._on_play()
	var game := screen._minigame as CraftStandInMinigame
	game.speed_value = speed
	game.precision_value = precision
	game.advance(6.0)
	game.submit()
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Saved ", path)
