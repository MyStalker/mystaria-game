extends Node
## Screenshots of the pause menu and the settings screen (S06) over the exploring HUD (needs a
## display; on Linux use xvfb-run):
##   <out>_pause.png               the pause menu (Resume, Settings, Quit game)
##   <out>_<category>.png          each settings category: gameplay, controls, interface,
##                                 accessibility, audio, automation
##   <out>_controls_end.png        Controls scrolled to the end (the fixed game keys)
##   <out>_interface_ui150.png     Interface at UI 150 % and text 150 % (the window shrinks to fit)
##   godot --path . res://tests/capture_settings.tscn -- --out=/tmp/settings [--size=1280x720]

const WORLD := preload("res://world/world.tscn")


func _ready() -> void:
	var out := "user://settings"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
	HotbarState.persist = false
	HotbarState.reset_persistent()
	AccessibilitySettings.persist = false
	AccessibilitySettings.reset()
	CraftSettings.persist = false
	CraftSettings.forget_loaded()
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	await _frames(30)
	PauseMenu.open()
	await _frames(6)
	await _shot(out + "_pause.png")
	for id: StringName in SettingsScreen.CATEGORIES:
		PauseMenu.open_settings(id)
		await _frames(6)
		await _shot("%s_%s.png" % [out, id])
		if id == &"controls":
			var page := PauseMenu.settings.find_child("Page", true, false) as ScrollContainer
			page.scroll_vertical = 100000
			await _frames(4)
			await _shot(out + "_controls_end.png")
	AccessibilitySettings.set_ui_scale(1.5)
	AccessibilitySettings.set_text_scale(1.5)
	PauseMenu.open_settings(&"interface")
	await _frames(8)
	await _shot(out + "_interface_ui150.png")
	AccessibilitySettings.reset()
	PauseMenu.close()
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
