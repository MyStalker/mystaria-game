extends Node
## Shots for lights on the hotbar (R4 lantern: the lantern works from any hotbar slot with no
## hand, a torch only burns in the off hand). Needs a display (Linux: xvfb-run). Run:
##   godot --path . --rendering-driver opengl3 res://tests/capture_hotbar_lights.tscn -- --out=/tmp/lights
## Files <out>/<nn>_<shot>.png (full screen) and <nn>_<shot>_dock.png (the dock, cut out, 2x):
##   lantern_lit        cave start: lantern lit, its button (slot 4) glowing, off hand empty
##   lantern_shuttered  the same after pressing its key: dark, slot plain
##   torch_held         lantern shut, the torch's button pressed: torch in the off hand, lit
##   both_lit           lantern and torch both giving light
##   inventory          the pack window with the torch in the off hand and the lantern in the pack
## Wandering enemies are off.

var main: Node
var out := "user://hotbar_lights"
var world: World
var n := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	CombatFeature.natural_spawns = false
	HotbarState.persist = false
	AccessibilitySettings.persist = false
	HotbarState.reset_persistent()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().physics_frame
	main.start_expedition(12345)
	await get_tree().physics_frame
	await get_tree().process_frame
	world = main.world
	var bar: HudHotbar = world.hud.hotbar
	var inv := world.context.inventory
	var lantern_slot := bar.layout.find(&"tools", &"item", &"oil_lantern")
	bar.layout.place_item(&"tools", lantern_slot + 1, &"torch")
	await _shoot("lantern_lit")
	print("press lantern: ", bar.activate(lantern_slot))
	await _shoot("lantern_shuttered")
	print("press torch: ", bar.activate(lantern_slot + 1))
	await _shoot("torch_held")
	print("press lantern: ", bar.activate(lantern_slot))
	await _shoot("both_lit")
	world.hud.inventory_window.visible = true
	world.hud.inventory_window.refresh()
	await _shoot("inventory", false)
	print("lantern in pack: %d, off hand: %s" % [inv.count(Defs.item(&"oil_lantern")), world.context.tools.off_hand.id])
	get_tree().quit()


func _shoot(shot: String, dock := true) -> void:
	for i in 12:
		await get_tree().physics_frame
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	n += 1
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%02d_%s.png" % [out, n, shot]
	img.save_png(path)
	print("saved ", path)
	if dock:
		# The HUD is laid out at the 1920x1080 base; the window may be smaller.
		var k := Vector2(img.get_size()) / get_viewport().get_visible_rect().size
		var g := world.hud.hotbar.get_global_rect().grow(8)
		var r := Rect2i(Vector2i(g.position * k), Vector2i(g.size * k))
		r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var crop := img.get_region(r)
		crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_NEAREST)
		crop.save_png("%s/%02d_%s_dock.png" % [out, n, shot])
