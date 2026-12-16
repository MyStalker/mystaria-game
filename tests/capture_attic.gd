extends Control
## Saves screenshots of Rascal's attic (the illustrated smithy) with the cursor glow. Needs a
## display (on Linux: xvfb-run). Usage:
##   godot --path . res://tests/capture_attic.tscn -- --out=/tmp/attic.png
##       [--variant=day|night] [--at=x,y (source px)] [--focus=id] [--reduced] [--flare]
##       [--overlay] (every mask's outline lit at once, to check alignment)
##       [--all] (every object answers the cursor, as in the forge: to shoot the bench and barrel)

func _ready() -> void:
	var out := "user://attic.png"
	var variant := &"day"
	var at := Vector2(-1, -1)
	var focus := &""
	var reduced := false
	var flare := false
	var overlay := false
	var all := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--variant="):
			variant = StringName(arg.trim_prefix("--variant="))
		elif arg.begins_with("--at="):
			var p := arg.trim_prefix("--at=").split(",")
			at = Vector2(p[0].to_float(), p[1].to_float())
		elif arg.begins_with("--focus="):
			focus = StringName(arg.trim_prefix("--focus="))
		elif arg == "--reduced":
			reduced = true
		elif arg == "--flare":
			flare = true
		elif arg == "--overlay":
			overlay = true
		elif arg == "--all":
			all = true
	AccessibilitySettings.persist = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var attic := AtticScreen.new()
	add_child(attic)
	await get_tree().process_frame
	attic.set_variant(variant)
	var view := attic.view
	view.reduced_override = 1 if reduced else 0
	if all:
		view.eligible = [] as Array[StringName]
		view.input_locked = false
	await get_tree().process_frame
	if overlay:
		_draw_overlay(view)
	elif focus != &"":
		view.focus_object(focus)
	elif at.x >= 0.0:
		var ev := InputEventMouseMotion.new()
		ev.position = view.to_local_point(at)
		ev.relative = Vector2(4, 0)
		view._gui_input(ev)
	for i in 20:
		await get_tree().process_frame
	if flare and view.target != &"":
		view.activate(view.target)
		await get_tree().create_timer(0.1).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("Saved ", out, " target=", view.target)
	get_tree().quit()


## Every hotspot outline in its own colour, for checking the traces against the art.
func _draw_overlay(view: InteriorView) -> void:
	var colours := [Color.GOLD, Color.CYAN, Color.MAGENTA, Color.LIME, Color.ORANGE, Color.DODGER_BLUE, Color.WHITE]
	var lines := Control.new()
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(lines)
	lines.draw.connect(func() -> void:
		var i := 0
		for id in view.hit.ids():
			for q in view.hit._contour[id]:
				lines.draw_rect(Rect2(view.to_local_point(q) - Vector2(1.5, 1.5), Vector2(3, 3)), colours[i % colours.size()])
			i += 1)
	lines.queue_redraw()
