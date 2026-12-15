extends TestCase
## The settings screen (S06): the pause menu's Settings opens it with the six approved categories,
## the existing settings sit in their categories, categories whose systems don't exist yet hold no
## controls, Escape steps back (settings, then the menu) while the game stays paused, and every
## setting changed here is saved by the store that owns it.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "S": &"floor" }
const ROWS := [
	"###########",
	"#....S....#",
	"#.........#",
	"###########",
]
const SCRATCH_ACCESS := "user://test_settings_accessibility.cfg"
const SCRATCH_CRAFT := "user://test_settings_crafting.cfg"

var world: World


func _make_world() -> World:
	SurvivalFeature.reset_persistent_stats()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(5, 1)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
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


func _settings() -> SettingsScreen:
	return PauseMenu.settings


func test_pause_menu_has_resume_settings_and_quit() -> void:
	PauseMenu.open()
	await get_tree().process_frame
	for n in ["Resume", "Settings", "QuitGame"]:
		var b := PauseMenu.find_child(n, true, false) as Button
		check(b != null and b.is_visible_in_tree(), "%s button shows in the menu" % n)
	check(not _settings().visible, "the settings screen starts closed")
	(PauseMenu.find_child("Settings", true, false) as Button).pressed.emit()
	check(PauseMenu.settings_open(), "Settings opens the settings screen")
	check(get_tree().paused, "the game stays paused")
	check(not (PauseMenu.find_child("Resume", true, false) as Button).is_visible_in_tree(), "the menu hides under it")
	_settings().back_button.pressed.emit()
	check(PauseMenu.is_open() and not PauseMenu.settings_open(), "Back returns to the menu")
	check(get_tree().paused, "still paused")
	await _cleanup()


func test_six_categories_in_approved_order() -> void:
	var s := _settings()
	check_eq(SettingsScreen.CATEGORIES, [&"gameplay", &"controls", &"interface", &"accessibility", &"audio", &"automation"],
			"the six approved categories, in order")
	var titles: Array[String] = []
	for id in SettingsScreen.CATEGORIES:
		titles.append(s.tabs[id].text)
	check_eq(titles, ["Gameplay", "Controls", "Interface", "Accessibility", "Audio", "Automation"], "tab names")
	PauseMenu.open_settings(&"audio")
	await get_tree().process_frame
	check_eq(s.category, &"audio", "opens on the asked category")
	check(s.tabs[&"audio"].button_pressed and not s.tabs[&"gameplay"].button_pressed, "its tab is selected")
	for id in SettingsScreen.CATEGORIES:
		check_eq(s.pages[id].visible, id == &"audio", "only the audio page shows (%s)" % id)
	s.tabs[&"controls"].pressed.emit()
	check_eq(s.category, &"controls", "a tab switches the page")
	await _cleanup()


func test_existing_settings_live_in_their_categories() -> void:
	var s := _settings()
	check(s.pages[&"audio"].is_ancestor_of(s.volume), "volume sliders under Audio")
	check(PauseMenu.volume == s.volume, "the menu's volume shortcut is the settings panel")
	check(s.pages[&"interface"].is_ancestor_of(s.ui_scale_slider), "interface size under Interface")
	check(s.pages[&"interface"].is_ancestor_of(s.text_scale_slider), "text size under Interface")
	check(s.pages[&"accessibility"].is_ancestor_of(s.reduced_effects), "reduced effects under Accessibility")
	check_eq(s.speed_buttons.size(), 4, "four minigame speeds")
	for option: float in [1.0, 0.85, 0.7, 0.5]:
		check(s.speed_buttons.has(option) and s.pages[&"accessibility"].is_ancestor_of(s.speed_buttons[option]),
				"minigame speed %d%% under Accessibility" % roundi(option * 100.0))
	check(s.pages[&"controls"].is_ancestor_of(s.rebind_button), "rebind entry under Controls")
	check(s.pages[&"controls"].is_ancestor_of(s.reset_keys_button), "reset keys under Controls")


func test_categories_without_systems_hold_no_controls() -> void:
	var s := _settings()
	for id: StringName in [&"gameplay", &"automation"]:
		check(not s.category_has_settings(id), "%s has no settings yet" % id)
		var controls := s.pages[id].find_children("*", "BaseButton", true, false) \
				+ s.pages[id].find_children("*", "Range", true, false)
		check_eq(controls.size(), 0, "%s holds no controls, greyed out or not" % id)
		var note := s.pages[id].find_child("NoneYet", true, false) as Label
		check(note != null and not note.text.is_empty(), "%s says it has none yet" % id)
	for id: StringName in [&"controls", &"interface", &"accessibility", &"audio"]:
		check(s.category_has_settings(id), "%s has settings" % id)
	for b in s.find_children("*", "BaseButton", true, false):
		check(not (b as BaseButton).disabled, "no greyed-out control (%s)" % b.name)


func test_escape_closes_settings_then_the_menu() -> void:
	_make_world()
	await physics_frames(3)
	_escape()
	await get_tree().process_frame
	check(PauseMenu.is_open(), "Escape opens the pause menu")
	PauseMenu.open_settings(&"interface")
	_escape()
	await get_tree().process_frame
	check(PauseMenu.is_open() and not PauseMenu.settings_open(), "Escape in settings goes back to the menu")
	check(get_tree().paused, "the game is still paused")
	_escape()
	await get_tree().process_frame
	check(not PauseMenu.is_open() and not get_tree().paused, "the next Escape resumes")
	await _cleanup()


func test_game_stays_paused_while_settings_are_open() -> void:
	_make_world()
	await physics_frames(3)
	world.rascal.move_intent_override = Vector2.RIGHT
	PauseMenu.open_settings(&"accessibility")
	var pos := world.rascal.global_position
	await physics_frames(10)
	check_eq(world.rascal.global_position, pos, "Rascal frozen while settings are open")
	check(_settings().process_mode == Node.PROCESS_MODE_INHERIT and PauseMenu.process_mode == Node.PROCESS_MODE_ALWAYS,
			"the settings screen runs with the menu while the tree is paused")
	world.rascal.move_intent_override = Vector2.ZERO
	await _cleanup()


func test_rebind_entry_starts_hotbar_rebind_mode() -> void:
	_make_world()
	await physics_frames(3)
	PauseMenu.open_settings(&"controls")
	var s := _settings()
	check(s.rebind_button.visible, "Rebind shows while a hotbar is on screen")
	s.rebind_button.pressed.emit()
	await get_tree().process_frame
	check(not PauseMenu.is_open() and not get_tree().paused, "the menu closes so the hotbar can be used")
	check(world.hud.hotbar.rebind_mode, "the hotbar is in rebind mode")
	_escape()
	await get_tree().process_frame
	check(not world.hud.hotbar.rebind_mode and not PauseMenu.is_open(), "Escape still belongs to rebind mode first")
	await _cleanup()


func test_rebind_entry_hidden_without_a_hotbar() -> void:
	PauseMenu.open_settings(&"controls")
	var s := _settings()
	check(not s.rebind_button.visible, "no hotbar on screen: no Rebind button")
	check((s.pages[&"controls"].find_child("RebindNote", true, false) as Control).visible, "a line says where rebinding happens")
	await _cleanup()


func test_reset_keys_and_key_lists() -> void:
	var kb := HotbarState.keybinds()
	kb.add(Keybinds.slot_target(0), KEY_Q)
	PauseMenu.open_settings(&"controls")
	var s := _settings()
	var grid := s.pages[&"controls"].find_child("HotbarKeys", true, false) as GridContainer
	var texts := grid.get_children().map(func(c: Node) -> String: return (c as Label).text)
	check(texts.has("Slot 1") and texts.has("End Turn"), "hotbar keys list slots and End Turn")
	check(texts.has(kb.full_label(Keybinds.slot_target(0))), "the list shows the current keys")
	s.reset_keys_button.pressed.emit()
	await get_tree().process_frame
	check_eq(kb.keys_for(Keybinds.slot_target(0)).size(), 1, "Reset hotbar keys restores the defaults")
	var game := s.pages[&"controls"].find_child("GameKeys", true, false) as GridContainer
	var names := game.get_children().map(func(c: Node) -> String: return (c as Label).text)
	check(names.has("Sprint") and names.has("Pack"), "game keys listed by readable name")
	check(not names.any(func(t: String) -> bool: return t.to_lower().begins_with("debug")), "no debug keys")
	await _cleanup()


func test_accessibility_settings_apply_and_persist() -> void:
	AccessibilitySettings.persist = true
	AccessibilitySettings.path = SCRATCH_ACCESS
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_ACCESS))
	AccessibilitySettings.reset()
	var s := _settings()
	PauseMenu.open_settings(&"accessibility")
	s.reduced_effects.button_pressed = true
	check(AccessibilitySettings.reduced_effects(), "Reduced effects applies at once")
	PauseMenu.open_settings(&"interface")
	s.ui_scale_slider.value = 1.25
	s.text_scale_slider.value = 1.2
	AccessibilitySettings.forget_loaded()
	check(AccessibilitySettings.reduced_effects(), "reduced effects saved")
	check_near(AccessibilitySettings.ui_scale(), 1.25, 0.001, "interface size saved")
	check_near(AccessibilitySettings.text_scale(), 1.2, 0.001, "text size saved")
	# The screen shows what is saved when it opens again.
	s.ui_scale_slider.set_value_no_signal(1.0)
	s.reduced_effects.set_pressed_no_signal(false)
	PauseMenu.close()
	PauseMenu.open_settings(&"interface")
	check_near(s.ui_scale_slider.value, 1.25, 0.001, "reopened: slider shows the saved size")
	check(s.reduced_effects.button_pressed, "reopened: toggle shows the saved state")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_ACCESS))
	AccessibilitySettings.persist = false
	AccessibilitySettings.path = AccessibilitySettings.PATH
	AccessibilitySettings.reset()
	s.refresh()
	await _cleanup()


func test_minigame_speed_applies_and_persists() -> void:
	CraftSettings.persist = true
	CraftSettings.path = SCRATCH_CRAFT
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_CRAFT))
	CraftSettings.forget_loaded()
	var rules := CraftRules.load_default()
	var s := _settings()
	PauseMenu.open_settings(&"accessibility")
	check(s.speed_buttons[1.0].button_pressed, "100% is chosen by default")
	s.speed_buttons[0.7].button_pressed = true
	s.speed_buttons[0.7].pressed.emit()
	CraftSettings.forget_loaded()
	check_near(CraftSettings.minigame_speed(rules.speed), 0.7, 0.001, "70% saved")
	CraftSettings.set_minigame_speed(0.5)
	s.refresh()
	check(s.speed_buttons[0.5].button_pressed and not s.speed_buttons[0.7].button_pressed,
			"a speed chosen in the crafting Guide shows here")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_CRAFT))
	CraftSettings.persist = false
	CraftSettings.path = CraftSettings.PATH
	CraftSettings.set_minigame_speed(1.0)
	await _cleanup()


func test_open_crafting_minigame_follows_a_speed_set_while_paused() -> void:
	CraftSettings.persist = false
	CraftSettings.set_minigame_speed(1.0)
	CraftMinigames.force_stand_in = true
	var session := CraftSession.standalone({})
	for item in [[&"iron_ore", 12], [&"coal", 6], [&"wooden_handle", 2]]:
		session.store.add(item[0], item[1])
	var screen := CraftScreen.new()
	screen.session = session
	screen.closable = false
	add_child(screen)
	await get_tree().process_frame
	check_near(screen.session.clock.speed, 1.0, 0.001, "starts at 100%")
	PauseMenu.open_settings(&"accessibility")
	_settings().speed_buttons[0.85].pressed.emit()
	check_near(screen.session.clock.speed, 1.0, 0.001, "nothing moves while paused")
	PauseMenu.close()
	check_near(screen.session.clock.speed, 0.85, 0.001, "the crafting clock takes the new speed on resume")
	CraftSettings.set_minigame_speed(1.0)
	CraftMinigames.force_stand_in = false
	screen.queue_free()
	await get_tree().process_frame


func test_settings_window_fits_at_large_ui_scale() -> void:
	var s := _settings()
	PauseMenu.open_settings(&"interface")
	for sc: float in [1.0, 1.5]:
		AccessibilitySettings.set_ui_scale(sc)
		await get_tree().process_frame
		await get_tree().process_frame
		var win := s.get_node(^"Window") as Control
		var area := s.get_global_rect()
		check(area.encloses(win.get_global_rect()), "the window stays on screen at UI %d%%" % roundi(sc * 100.0))
	AccessibilitySettings.reset()
	await _cleanup()
