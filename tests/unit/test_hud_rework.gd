extends TestCase
## The HUD rework: vitals (top left since v05) with food and water folding away in combat (never
## popping), bold centred bar numbers, the circular minimap with the quest tracker under it,
## tutorial windows, the pause menu on Escape (freezes everything, shares Escape with the hotbar's
## rebind mode) and the display face on tooltips.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "S": &"floor" }
const ROWS := [
	"###########",
	"#....S....#",
	"#.........#",
	"###########",
]
const SPAWN := Vector2i(5, 1)

var world: World


func _make_world(kind: StringName = &"underground") -> World:
	SurvivalFeature.reset_persistent_stats()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = SPAWN
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, kind)
	return world


func _cleanup() -> void:
	if PauseMenu.is_open():
		PauseMenu.close()
	get_tree().paused = false
	if is_instance_valid(world):
		world.queue_free()
	await get_tree().create_timer(Audio.QUIT_SILENCE_SECONDS + 0.05).timeout


func _escape() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = true
	get_viewport().push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	get_viewport().push_input(up)


func _seconds(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame


func _vitals() -> SurvivalHud:
	return (world.features.get_node(^"Survival") as SurvivalFeature).hud_panel


## v05 (Stalker, Dec 15): the vitals sit at the top left and Health and Mana stay fixed while food
## and water fade out (never pop) over the same ~1.5 s. Was: bottom left, health sliding down.
func test_food_and_water_fade_out_while_health_and_mana_stay_fixed() -> void:
	_make_world()
	await physics_frames(3)
	var v := _vitals()
	var screen := v.get_viewport_rect().size
	check(v.get_global_rect().position.y < 60.0 and v.get_global_rect().position.x < 60.0, "vitals at the top left")
	var health: Control = v._bars[&"health"]
	var y_before := health.get_global_rect().position.y
	v.set_combat_layout(true)
	await get_tree().process_frame
	check(v.row_opacity(&"food") > 0.9 and v.row_opacity(&"water") > 0.9, "food and water don't vanish when combat starts")
	await _seconds(0.6)
	var mid := v.row_opacity(&"water")
	check(mid > 0.0 and mid < 1.0, "water part-way through its fade (%.2f)" % mid)
	await _seconds(SurvivalHud.COMBAT_FADE_SECONDS)
	check_eq(v.row_opacity(&"food"), 0.0, "food faded out")
	check(not v._rows[&"water"].visible, "water folded away")
	await get_tree().process_frame
	var y_after := health.get_global_rect().position.y
	check_near(y_after, y_before, 0.5, "health stays where it was")
	check(v.get_global_rect().end.y < screen.y * 0.5, "the vitals stay at the top")
	v.set_combat_layout(false)
	await get_tree().process_frame
	check(v.row_opacity(&"food") < 0.1, "food comes back gradually, not at once")
	await _seconds(SurvivalHud.COMBAT_FADE_SECONDS + 0.2)
	check_eq(v.row_opacity(&"food"), 1.0, "food back after combat")
	await _cleanup()


func test_bar_numbers_are_centred_and_bold() -> void:
	_make_world()
	await physics_frames(3)
	var bar := _vitals()._bars[&"mana"] as UiResourceBar
	await get_tree().process_frame
	check(bar.value_text.contains("/"), "mana number on the bar (%s)" % bar.value_text)
	var label := bar.get_node(^"ValueText") as Label
	check(label != null and label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and label.vertical_alignment == VERTICAL_ALIGNMENT_CENTER, "centred")
	if label != null:
		var f := label.get_theme_font("font") as FontVariation
		check(f != null and int(f.variation_opentype.values()[0]) >= UiTheme.WGHT_BOLD, "bold")
	await _cleanup()


func test_quest_tracker_sits_under_the_circular_minimap() -> void:
	_make_world()
	await physics_frames(3)
	await get_tree().process_frame
	var mm := world.hud.find_child("Minimap", true, false) as Minimap
	check(mm != null, "minimap present")
	var qt := world.hud.quest_tracker
	check(qt.visible and qt.text().contains("Capture three escaped runts"), "active bounty tracked (%s)" % qt.text())
	if mm != null:
		check(qt.get_global_rect().position.y >= mm.get_global_rect().end.y - 1.0, "tracker under the minimap")
		check(mm.material is ShaderMaterial, "minimap clipped to a disc")
		check(mm.get_node_or_null(^"Border") != null, "minimap has its border ring")
	await _cleanup()


func test_tutorial_window_opens_and_closes() -> void:
	_make_world()
	await physics_frames(2)
	var w := world.hud.show_tutorial("Capture", "Press [b]E[/b] beside her.")
	await get_tree().process_frame
	await get_tree().process_frame
	check(w is UiFrame and world.hud.tutorial_visible(), "tutorial in a framed window")
	check_eq(w.body_text(), "Press E beside her.", "body text")
	var centre := w.get_global_rect().get_center().x
	check(absf(centre - w.get_viewport_rect().size.x * 0.5) < 2.0, "window centred (%.0f)" % centre)
	_escape()
	await get_tree().process_frame
	check(not world.hud.tutorial_visible(), "Escape closes the tutorial")
	check(not PauseMenu.is_open(), "...without opening the pause menu")
	await _cleanup()


func test_escape_pauses_everything_and_resumes() -> void:
	_make_world()
	await physics_frames(3)
	world.rascal.move_intent_override = Vector2.RIGHT
	await physics_frames(5)
	_escape()
	await get_tree().process_frame
	check(PauseMenu.is_open() and get_tree().paused, "Escape opens the pause menu and pauses the tree")
	var pos := world.rascal.global_position
	await physics_frames(10)
	check_eq(world.rascal.global_position, pos, "Rascal frozen while paused")
	check(PauseMenu.find_child("QuitGame", true, false) != null, "Quit game button")
	check(PauseMenu.find_child("Settings", true, false) != null, "Settings button")
	# S06: the sound sliders moved into Settings > Audio.
	PauseMenu.open_settings(&"audio")
	check(PauseMenu.volume != null and PauseMenu.volume.is_visible_in_tree(), "sound sliders in Settings > Audio")
	_escape()
	await get_tree().process_frame
	check(PauseMenu.is_open() and not PauseMenu.settings_open(), "Escape leaves the settings first")
	_escape()
	await get_tree().process_frame
	check(not PauseMenu.is_open() and not get_tree().paused, "Escape resumes")
	world.rascal.move_intent_override = Vector2.ZERO
	await _cleanup()


func test_escape_in_rebind_mode_never_pauses() -> void:
	_make_world()
	await physics_frames(3)
	var bar := world.hud.hotbar
	bar.start_rebind()
	_escape()
	await get_tree().process_frame
	check(not PauseMenu.is_open(), "Escape in rebind mode belongs to the hotbar")
	check(not bar.rebind_mode, "and finishes rebind mode (nothing pointed at)")
	_escape()
	await get_tree().process_frame
	check(PauseMenu.is_open(), "the next Escape pauses")
	await _cleanup()


func test_pause_freezes_a_crafting_minigame_clock() -> void:
	# Pausing stops _process everywhere except PROCESS_MODE_ALWAYS nodes; minigame clocks tick in
	# _process, so a paused tree freezes them.
	var ticks := [0]
	PauseMenu.open()
	var counter := func() -> void: ticks[0] += 1
	var timer := get_tree().create_timer(0.05, false)
	timer.timeout.connect(counter)
	await _seconds(0.2)
	check_eq(ticks[0], 0, "a pausable timer does not fire while paused")
	PauseMenu.close()
	await _seconds(0.2)
	check_eq(ticks[0], 1, "it fires once resumed")


func test_tooltips_use_the_display_face() -> void:
	var body := UiTooltip.build("Trail bread\nRestores food.")
	var title := body.get_child(0) as Label
	var line := body.get_child(1) as Label
	var display := load(UiTokens.FONT_DISPLAY)
	check((title.get_theme_font("font") as FontVariation).base_font == display, "tooltip title in Lanternwood")
	check((line.get_theme_font("font") as FontVariation).base_font == display, "tooltip details in Lanternwood")
	UiTheme.build()
	check((ThemeDB.get_default_theme().get_font("font", "TooltipLabel") as FontVariation).base_font == display, "plain tooltips too")
	body.free()
