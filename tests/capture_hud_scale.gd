extends Node
## F2 resolution and scale check: the exploring HUD (vitals, hotbar, minimap, quest tracker, a
## prompt, a hint and the controls line) at the six target resolutions, each at the default
## 100 % and at both scale extremes. Needs a display big enough for 4K (use a 3840x2160 Xvfb):
##   xvfb-run -a -s "-screen 0 3840x2160x24" godot --path . --rendering-driver opengl3 \
##       res://tests/capture_hud_scale.tscn -- --out=/tmp/scale [--only=1280x720]
## Saves <out>_<W>x<H>_<preset>.png for presets ui100 (UI 100 %, text 100 %), ui75 (UI 75 %,
## text 100 %) and ui150_text150 (UI 150 %, text 150 %), and <out>_small_text.txt: every visible
## HUD label whose text lands below 12 px on screen (the 720p readability goal), per shot.
## Text drawn in code (slot counts, bar numbers) is not in that list.

const WORLD := preload("res://world/world.tscn")
const SIZES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160),
		Vector2i(1920, 1200), Vector2i(3440, 1440)]
const PRESETS := [["ui100", 1.0, 1.0], ["ui75", 0.75, 1.0], ["ui150_text150", 1.5, 1.5]]
const MIN_PX := 12.0

var _report := PackedStringArray()


func _ready() -> void:
	var out := "user://scale"
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	AccessibilitySettings.persist = false
	HotbarState.persist = false
	HotbarState.reset_persistent()
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	var ctx := world.context
	ctx.inventory.add(Defs.item(&"trail_bread"), 3)
	var prompt := Label.new()
	prompt.text = "E: Leave the cave"
	ctx.hud.add_prompt(prompt)
	await _frames(20)
	for sz: Vector2i in SIZES:
		if not only.is_empty() and only != "%dx%d" % [sz.x, sz.y]:
			continue
		get_window().size = sz
		for p: Array in PRESETS:
			AccessibilitySettings.set_ui_scale(p[1])
			AccessibilitySettings.set_text_scale(p[2])
			ctx.hud.show_hint("Tools repaired", 30.0)
			await _frames(8)
			var tag := "%dx%d_%s" % [sz.x, sz.y, p[0]]
			await _shot("%s_%s.png" % [out, tag])
			_check_text(ctx.hud, tag)
	AccessibilitySettings.reset()
	var f := FileAccess.open(out + "_small_text.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_report) + "\n")
		print("saved ", out + "_small_text.txt")
	get_tree().quit()


## Lists every visible label (and button text) under the HUD whose glyphs land below MIN_PX.
func _check_text(hud: CanvasLayer, tag: String) -> void:
	var win := Vector2(get_window().size)
	var vis := get_viewport().get_visible_rect().size
	var stretch := minf(win.x / vis.x, win.y / vis.y)
	var small := PackedStringArray()
	for n in hud.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button or c is RichTextLabel):
			continue
		var text := ""
		var fs := 0
		if c is Label:
			text = (c as Label).text
			fs = c.get_theme_font_size("font_size")
		elif c is Button:
			text = (c as Button).text
			fs = c.get_theme_font_size("font_size")
		else:
			text = (c as RichTextLabel).get_parsed_text()
			fs = c.get_theme_font_size("normal_font_size")
		if text.strip_edges().is_empty():
			continue
		var px := fs * c.get_global_transform().get_scale().y * stretch
		if px < MIN_PX:
			small.append("  %.1f px  %s  \"%s\"" % [px, c.name, text.substr(0, 40).replace("\n", " ")])
	_report.append("%s: %d label(s) below %d px" % [tag, small.size(), int(MIN_PX)])
	_report.append_array(small)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
