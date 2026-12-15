extends Node
## Screenshots of the F10 test and debug panel (S12: native 1080p, plain DevTheme styling) over the
## running hub (needs a display; on Linux use xvfb-run):
##   <out>_actions.png        the Actions tab
##   <out>_overlays.png       the Overlays tab, with the tile grid switched on
##   <out>_balance.png        the Balance tab
##   <out>_balance_end.png    the Balance tab scrolled to the end
##   godot --path . res://tests/capture_debug_panel.tscn -- --out=/tmp/debug [--size=1280x720]

const MAIN := preload("res://scenes/main.tscn")


func _ready() -> void:
	var out := "user://debug"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
	SurvivalFeature.reset_persistent_stats()
	var main := MAIN.instantiate()
	add_child(main)
	await _frames(30)
	var panel: DebugPanel = main.debug_panel
	panel.open()
	var tabs := panel.find_children("*", "TabContainer", true, false)[0] as TabContainer
	await _frames(6)
	await _shot(out + "_actions.png")
	tabs.current_tab = 1
	panel._flag_boxes[&"grid"].button_pressed = true
	await _frames(6)
	await _shot(out + "_overlays.png")
	panel._flag_boxes[&"grid"].button_pressed = false
	tabs.current_tab = 2
	await _frames(6)
	await _shot(out + "_balance.png")
	(tabs.get_current_tab_control() as ScrollContainer).scroll_vertical = 100000
	await _frames(6)
	await _shot(out + "_balance_end.png")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
