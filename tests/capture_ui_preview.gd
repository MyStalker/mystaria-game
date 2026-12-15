extends Node
## Screenshots of the UI pilot preview (every component and state). Needs a display (xvfb-run).
##   godot --path . res://tests/capture_ui_preview.tscn -- --out=/tmp/ui [--size=1920x1080]
## Saves <out>_preview_top.png, <out>_preview_buttons.png (the button states, one live button
## with keyboard focus and one toggled on), one <out>_preview_<part>.png per overhaul section (hud,
## pack_and_home, character, dialogue, combat, crafting, settings_and_dev), <out>_preview_bottom.png
## and <out>_preview_settings.png (the settings screen opened over it) at the window size given.

var out := "user://ui"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
	var preview: UiPreview = load("res://ui/preview/ui_preview.tscn").instantiate()
	add_child(preview)
	await _frames(10)
	await _shot("preview_top")
	var scroll := preview.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	var live: Array[Button] = []
	for b in preview.find_children("*", "Button", true, false):
		if (b as Button).text in ["Craft", "Toggle me", "Filter: ore"]:
			live.append(b)
	if not live.is_empty():
		scroll.ensure_control_visible(live[0])
		await _frames(2)
		scroll.scroll_vertical += int(scroll.size.y * 0.35)
		for b in live:
			if b.toggle_mode:
				b.button_pressed = true
		live[0].focus_mode = Control.FOCUS_ALL
		live[0].grab_focus()
		await _frames(5)
		await _shot("preview_buttons")
	# One shot per overhaul section (UiPreviewSections), each scrolled to the top of the view.
	for section in preview.find_children("Overhaul*", "", true, false):
		scroll.scroll_vertical = int((section as Control).get_global_rect().position.y
			- scroll.get_global_rect().position.y) + scroll.scroll_vertical
		await _frames(4)
		await _shot("preview_" + String(section.name).trim_prefix("Overhaul").to_snake_case())
	scroll.scroll_vertical = 100000
	await _frames(5)
	await _shot("preview_bottom")
	# The settings screen opened from the preview, over it.
	UiPreviewSections.open_settings(preview)
	await _frames(5)
	await _shot("preview_settings")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s_%s.png" % [out, tag])
	print("saved ", "%s_%s.png" % [out, tag])
