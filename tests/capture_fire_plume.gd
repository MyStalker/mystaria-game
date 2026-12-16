extends Control
## Morrie's moving-coal fire pilot (December 16): one coal in the smelting hearth, recorded as a
## labelled debug replay, because a burning lump is too heavy to drag with the brush in play and
## the bellows can't be pumped while the mouse holds a tool. The script moves the coal and presses
## the bellows; nothing about the fire's fuel, burn, heat or spread is changed. Needs a display:
##   godot --path . --resolution 1920x1080 res://tests/capture_fire_plume.tscn -- --out=/tmp/plume [--mode=plume|flames]
## Writes <out>/<mode>/frame_0000.png ... at 30 fps, and the four stills
## <out>/<mode>_1_idle.png, _2_drag.png, _3_drag_bellows.png, _4_settle.png.
## --mode=flames records the same replay with today's separate flames, for comparison.

const DT := 1.0 / 60.0
## Phases: [name, seconds, from x, to x, pumps at these seconds into the phase].
const PHASES := [
	["idle", 1.0, 28.0, 28.0, []],
	["drag", 0.7, 28.0, 74.0, []],
	["drag_bellows", 0.8, 74.0, 26.0, [0.15, 0.5]],
	["settle", 1.6, 26.0, 26.0, []],
]
const STILL_AT := { "idle": 0.8, "drag": 0.5, "drag_bellows": 0.42, "settle": 1.2 }

var _label: Label


func _ready() -> void:
	var out := "user://fire_plume"
	var mode := "plume"
	AccessibilitySettings.persist = false
	AccessibilitySettings.reset()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--mode="):
			mode = arg.trim_prefix("--mode=")
	DirAccess.make_dir_recursive_absolute("%s/%s" % [out, mode])
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.offset_top = 100  # the step bar's room in the real crafting screen
	add_child(stage)
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": 7})
	var game := CraftBench.open(CraftMinigames.find(&"smelt").scene, ctx, stage) as SmeltingMinigame
	var view: SmeltingView = game._view
	view.fx.plume = mode == "plume"
	_label = Label.new()
	_label.position = Vector2(24, 18)
	_label.add_theme_font_size_override("font_size", 26)
	_label.add_theme_color_override("font_color", Color(1, 0.95, 0.8))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 8)
	add_child(_label)
	# Warm the hearth with play, then leave one coal.
	while game.running and game.elapsed() < 6.0:
		SmeltingBots.perfect(game, DT)
		game.advance(DT)
	game.stop_brush()
	# Put the shovel back over its pile, out of the bed.
	var sh := game.shovel
	var park := Vector2(sh.pile_rect.get_center().x, game.cfg.bot_carry_y)
	var carry := {}
	for i in 400:
		if SmeltingBots._carry(game, carry, park, DT, game.cfg.bot_carry_speed, game.cfg.bot_carry_accel):
			break
		game.advance(DT)
	var box := game.firebox
	box.pieces.clear()
	var coal := box.add_piece(Vector2(28.0, box.height - 8.0), 1.0)
	var temp := game.band_max - 20.0
	for i in 90:
		game.temperature = temp
		box.step(DT)
		game.advance(DT)
	var rest_y := coal.pos.y
	view.pointer = Vector2(-1000, -1000)
	view.hover = &""
	var frame := 0
	var tick := 0
	for ph in PHASES:
		var name: String = ph[0]
		var secs: float = ph[1]
		var pumps: Array = ph[4].duplicate()
		var t := 0.0
		var still_done := false
		while t < secs - 0.0001:
			var f := clampf(t / secs, 0.0, 1.0)
			var e := f * f * (3.0 - 2.0 * f)  # ease in and out, like a hand
			coal.pos = Vector2(lerpf(ph[2], ph[3], e), rest_y)
			coal.prev = coal.pos
			coal.vel = Vector2.ZERO
			if not pumps.is_empty() and t >= pumps[0]:
				pumps.pop_front()
				if not game.pump():
					game.pumps += 1  # out of stamina: show the gust anyway (replay only)
			game.temperature = temp
			game.advance(DT)
			coal.pos.y = rest_y
			t += DT
			tick += 1
			var label: String = "Debug replay (scripted): %s" % {
				"idle": "idle", "drag": "sideways drag, no bellows",
				"drag_bellows": "drag back, bellows pumped mid-drag", "settle": "released, settling"}[name]
			_label.text = "%s   |   %s" % [label, "plume pilot" if mode == "plume" else "current flames"]
			var want_still: bool = not still_done and t >= float(STILL_AT[name])
			if tick % 2 == 0 or want_still:
				view.queue_redraw()
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				if tick % 2 == 0:
					img.save_png("%s/%s/frame_%04d.png" % [out, mode, frame])
					frame += 1
				if want_still:
					still_done = true
					var idx: int = PHASES.find(ph) + 1
					img.save_png("%s/%s_%d_%s.png" % [out, mode, idx, name])
					print("still %s_%d_%s at coal x %.1f, pumps %d" % [mode, idx, name, coal.pos.x, game.pumps])
	print("Saved %d frames to %s/%s" % [frame, out, mode])
	get_tree().quit()
