extends TestCase
## The crafting screen and the workshop in the world: the step bar's colours and letters, the
## quality review, the Guide pausing play, the speed setting, and the stations beside home.

const WORLD := preload("res://world/world.tscn")


func _screen(options: Dictionary = {}) -> CraftScreen:
	CraftSettings.persist = false
	CraftMinigames.force_stand_in = true
	var session := CraftSession.standalone(options)
	for item in [[&"iron_ore", 12], [&"coal", 6], [&"wooden_handle", 2]]:
		session.store.add(item[0], item[1])
	var screen := CraftScreen.new()
	screen.session = session
	screen.closable = false
	add_child(screen)
	return screen


## Plays the current step with the stand-in at the given scores and waits for the review.
func _play_step(screen: CraftScreen, speed: float, precision: float) -> void:
	screen._on_play()
	var game := screen._minigame as CraftStandInMinigame
	if game == null:
		failures.append("no stand-in minigame opened")
		return
	game.speed_value = speed
	game.precision_value = precision
	game.submit()
	await get_tree().process_frame
	await get_tree().process_frame


func _cleanup(screen: CraftScreen) -> void:
	CraftMinigames.force_stand_in = false
	screen.queue_free()


func test_step_bar_colours_and_letters() -> void:
	var screen := _screen()
	await get_tree().process_frame
	screen._start_run(&"boughsteel_pickaxe")
	var chips := screen._step_bar.chip_states()
	check_eq(chips[0].name, "Alloy", "alloying comes first from raw ore")
	await _play_step(screen, 1.0, 1.0)  # alloy S
	screen._enter_step()
	chips = screen._step_bar.chip_states()
	check_eq(chips.map(func(c: Dictionary) -> String: return c.name), ["Alloy", "Smelt", "Cast", "Forge", "Quench", "Assemble"], "one chip per step, in order")
	check(chips[1].current, "the smelting chip has the bright outline")
	check_eq(chips[1].letter, "", "pending chips show no letter")
	check_eq(chips[1].colour, screen.session.rules.grades.colour_pending.darkened(0.45), "pending chips are grey")
	await _play_step(screen, 1.0, 1.0)  # S
	chips = screen._step_bar.chip_states()
	check_eq(chips[1].letter, "S", "a finished chip shows its letter")
	check_eq(chips[1].colour.to_html(false), "e8b923", "S fills gold")
	check(chips[2].current, "the outline moves to the next step")
	check_eq(screen.mode, CraftScreen.Mode.REVIEW, "every step ends with a quality review")
	screen._enter_step()
	await _play_step(screen, 0.8, 0.8)  # A
	check_eq(screen._step_bar.chip_states()[2].colour.to_html(false), "3fa34d", "A fills green")
	screen._enter_step()
	await _play_step(screen, 0.6, 0.6)  # B
	check_eq(screen._step_bar.chip_states()[3].colour.to_html(false), "f2e24b", "B fills yellow")
	var pip: Dictionary = screen._step_bar.chip_states()[4]
	check_eq(pip.pip, CraftGrade.B, "the next chip's pip shows the best grade still possible")
	check(String(pip.tooltip).begins_with("Best possible: B."), "with the reason on hover: %s" % pip.tooltip)
	screen._enter_step()
	await _play_step(screen, 0.4, 0.4)  # C
	check_eq(screen._step_bar.chip_states()[4].colour.to_html(false), "d64541", "C fills red")
	screen._enter_step()
	check(not screen._assembling, "assembly is played, not automatic")
	await _play_step(screen, 1.0, 1.0)  # a perfect fit, but the head is C
	check_eq(screen._step_bar.chip_states()[5].letter, "C", "assembly is capped by the head's grade")
	check_eq(CraftItems.count(screen.session.inventory, &"boughsteel_pickaxe", CraftGrade.C), 1, "a grade C pickaxe was made")
	_cleanup(screen)


func test_f_stops_the_bar() -> void:
	var screen := _screen()
	await get_tree().process_frame
	screen._start_run(&"boughsteel_pickaxe")
	await _play_step(screen, 0.2, 0.2)
	var chips := screen._step_bar.chip_states()
	check_eq(chips[0].letter, "F", "the failed chip shows F")
	check_eq(chips[0].status, CraftChainEntry.Status.FAILED, "and is marked failed")
	check_eq(chips[0].colour, screen.session.rules.grades.colour_f, "in near-black")
	check(screen.run.is_finished(), "the run stopped")
	check_eq(chips[1].letter, "", "later chips stay undone")
	_cleanup(screen)


func test_guide_pauses_the_minigame_and_sets_speed() -> void:
	var screen := _screen()
	await get_tree().process_frame
	screen._start_run(&"boughsteel_billets")
	screen._on_play()
	var game := screen._minigame
	game.advance(1.0)
	screen._open_guide()
	check(screen._guide_layer.visible, "the Guide opens")
	check(game.is_paused(), "and pauses the minigame")
	game.advance(3.0)
	check_near(game.elapsed(), 1.0, 0.001, "no minigame time passes while it is open")
	screen._on_speed_chosen(0.5)
	check_near(screen.session.clock.speed, 0.5, 0.001, "choosing 50% slows the minigame clock")
	check_near(CraftSettings.minigame_speed(screen.session.rules.speed), 0.5, 0.001, "and is remembered")
	screen._close_guide()
	check(not game.is_paused(), "closing the Guide resumes play")
	game.advance(2.0)
	check_near(game.elapsed(), 2.0, 0.001, "two real seconds at 50% are one minigame second")
	check(screen.is_busy(), "the screen will not close mid-step")
	CraftSettings.set_minigame_speed(1.0)
	_cleanup(screen)


func test_home_offers_repeat_whole_item_after_a_first_craft() -> void:
	var screen := _screen()
	await get_tree().process_frame
	screen._start_run(&"boughsteel_billets")
	for i in 3:  # alloy, smelt, cast
		if i > 0:
			screen._enter_step()
		await _play_step(screen, 1.0, 1.0)
	check(screen.run.is_finished(), "the billets are made")
	screen._go_home()
	var preview := screen.session.start_run(&"boughsteel_billets")
	check(preview.can_repeat_all(), "now the whole item can be repeated")
	screen._repeat_whole(&"boughsteel_billets")
	check_eq(screen.mode, CraftScreen.Mode.SUMMARY, "repeating shows a summary")
	check_eq(CraftItems.count(screen.session.inventory, &"boughsteel_billet", CraftGrade.S), 4, "two more S billets")
	_cleanup(screen)


func test_workshop_door_stands_beside_home_and_opens_with_e() -> void:
	CraftingFeature.reset_persistent()
	SurvivalFeature.reset_persistent_stats()
	CraftSettings.persist = false
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(SandboxMap.build(), &"sandbox")
	await get_tree().process_frame
	await get_tree().process_frame
	var feature: CraftingFeature = world.features.get_node(^"Crafting")
	check_eq(feature.props.size(), 1, "one thing stands for the workshop: its door")
	check(feature.door is WorkshopDoorProp, "the door with the anvil sign")
	var bed := world.get_node_or_null(^"Props/HomeBed") as Node2D
	var sign_post := world.get_node_or_null(^"Props/SurfaceTrailSign") as Node2D
	for p in feature.props:
		check(not world.context.terrain.is_solid(Grid.world_to_cell(p.position)), "the door stands on open floor")
		if bed != null:
			check(p.position.distance_to(bed.position) > 2.5 * Grid.TILE_SIZE, "the door keeps clear of the bed's E prompt")
		if sign_post != null:
			check(p.position.distance_to(sign_post.position) > 2.5 * Grid.TILE_SIZE, "and of the signpost's")
	world.rascal.global_position = feature.props[0].global_position + Vector2(0, Grid.TILE_SIZE)
	await get_tree().process_frame
	check(feature.door_in_range(), "Rascal is at the workshop door")
	var e := InputEventAction.new()
	e.action = &"interact"
	e.pressed = true
	feature._unhandled_input(e)
	check(feature.in_attic(), "E at the door goes through into the attic")
	check(not feature.is_open(), "into the room, not straight into the crafting screen")
	feature.close_attic()
	feature.open_screen()
	check(feature.is_open(), "the crafting screen opens")
	check_native_ui(feature.screen, "the crafting screen in the world")
	check(not world.rascal.input_enabled, "Rascal stops responding to movement while it is open")
	check(feature.session.vitals.stats != null, "crafting spends survival's mana, food and water")
	check(feature.session.inventory == world.context.inventory, "and uses Rascal's own inventory")
	feature.close_screen()
	check(not feature.is_open(), "it closes")
	check(world.rascal.input_enabled, "and Rascal can move again")
	CraftingFeature.progress().silver = 12
	world.queue_free()
	await get_tree().process_frame
	check_near(CraftingFeature.progress().silver, 12.0, 0.001, "progress outlives the world")
	CraftingFeature.reset_persistent()
	check_near(CraftingFeature.progress().silver, 0.0, 0.001, "a new game starts with no silver (the shop grants the starting amount)")


func test_no_workshop_underground() -> void:
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(4242), &"underground")
	await get_tree().process_frame
	await get_tree().process_frame
	var feature: CraftingFeature = world.features.get_node(^"Crafting")
	check_eq(feature.props.size(), 0, "no workshop door in a cave")
	world.queue_free()
	await get_tree().process_frame
