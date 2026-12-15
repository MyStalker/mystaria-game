extends TestCase
## F2: the UI scale (75 to 150 %) and text scale (100 to 150 %) settings clamp, persist like the
## other accessibility settings, apply live to the HUD and the pause menu, and reset cleanly.

const WORLD := preload("res://world/world.tscn")
const SCRATCH := "user://test_accessibility_scale.cfg"

var world: World


func _make_world() -> void:
	world = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")


func _cleanup() -> void:
	AccessibilitySettings.reset()
	if world != null:
		world.queue_free()
		world = null
	await get_tree().process_frame


func test_scales_clamp_to_their_ranges() -> void:
	AccessibilitySettings.reset()
	AccessibilitySettings.set_ui_scale(3.0)
	check_eq(AccessibilitySettings.ui_scale(), 1.5, "UI scale tops out at 150 %")
	AccessibilitySettings.set_ui_scale(0.2)
	check_eq(AccessibilitySettings.ui_scale(), 0.75, "UI scale bottoms out at 75 %")
	AccessibilitySettings.set_text_scale(0.5)
	check_eq(AccessibilitySettings.text_scale(), 1.0, "text scale never below 100 %")
	AccessibilitySettings.set_text_scale(9.0)
	check_eq(AccessibilitySettings.text_scale(), 1.5, "text scale tops out at 150 %")
	AccessibilitySettings.reset()
	check_eq(AccessibilitySettings.ui_scale(), 1.0, "reset: UI scale 100 %")
	check_eq(UiTheme.text_scale(), 1.0, "reset: theme text back to 100 %")


func test_scales_persist_to_the_settings_file() -> void:
	var was_path := AccessibilitySettings.path
	AccessibilitySettings.path = SCRATCH
	AccessibilitySettings.persist = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH))
	AccessibilitySettings.forget_loaded()
	AccessibilitySettings.set_ui_scale(1.25)
	AccessibilitySettings.set_text_scale(1.2)
	AccessibilitySettings.forget_loaded()
	check_near(AccessibilitySettings.ui_scale(), 1.25, 0.001, "UI scale read back from the file")
	check_near(AccessibilitySettings.text_scale(), 1.2, 0.001, "text scale read back from the file")
	check_near(UiTheme.text_scale(), 1.2, 0.001, "loading hands the text scale to the theme")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH))
	AccessibilitySettings.persist = false
	AccessibilitySettings.path = was_path
	AccessibilitySettings.reset()


func test_ui_scale_applies_live_to_the_hud() -> void:
	AccessibilitySettings.reset()
	_make_world()
	await physics_frames(2)
	var root := world.hud.native_root
	var area := root.get_viewport().get_visible_rect().size
	check(root is UiScaleRoot, "HUD regions live under a UiScaleRoot")
	check_near(root.scale.x, 1.0, 0.001, "100 % to start")
	AccessibilitySettings.set_ui_scale(1.5)
	await get_tree().process_frame
	await get_tree().process_frame
	check_near(root.scale.x, 1.5, 0.001, "HUD drawn at 150 % without a restart")
	check(root.size.distance_to(area / 1.5) < 1.0, "HUD root covers the screen at 150 % (%s)" % root.size)
	var minimap := world.hud.find_child("Minimap", true, false) as Control
	if minimap != null:
		await get_tree().process_frame
		var r := minimap.get_global_rect()
		check(r.end.x <= area.x + 1.0 and r.position.y >= -1.0, "minimap stays on screen at 150 % (%s)" % r)
	AccessibilitySettings.set_ui_scale(0.75)
	await get_tree().process_frame
	check_near(root.scale.x, 0.75, 0.001, "and at 75 %")
	await _cleanup()


func test_text_scale_applies_live_to_hud_text() -> void:
	AccessibilitySettings.reset()
	_make_world()
	await physics_frames(2)
	world.hud.show_hint("Inventory full", 5.0)
	await get_tree().process_frame
	var hint := world.hud.find_child("Hint", true, false) as Label
	var before := hint.get_theme_font_size("font_size")
	AccessibilitySettings.set_text_scale(1.5)
	await get_tree().process_frame
	check_eq(hint.get_theme_font_size("font_size"), roundi(before * 1.5), "hint text grows to 150 % live")
	await _cleanup()


func test_pause_menu_has_both_scale_sliders() -> void:
	AccessibilitySettings.reset()
	var menu := get_tree().root.get_node("PauseMenu")
	check(menu.ui_scale_slider != null and menu.text_scale_slider != null, "both sliders built")
	check_near(menu.ui_scale_slider.min_value, 0.75, 0.001, "UI slider from 75 %")
	check_near(menu.ui_scale_slider.max_value, 1.5, 0.001, "UI slider to 150 %")
	check_near(menu.text_scale_slider.min_value, 1.0, 0.001, "text slider from 100 %")
	check_near(menu.text_scale_slider.max_value, 1.5, 0.001, "text slider to 150 %")
	menu.ui_scale_slider.value = 1.25
	check_near(AccessibilitySettings.ui_scale(), 1.25, 0.001, "a key step on the UI slider applies at once")
	menu.text_scale_slider.value = 1.1
	check_near(AccessibilitySettings.text_scale(), 1.1, 0.001, "a key step on the text slider applies at once")
	AccessibilitySettings.reset()
	menu.ui_scale_slider.set_value_no_signal(1.0)
	menu.text_scale_slider.set_value_no_signal(1.0)
