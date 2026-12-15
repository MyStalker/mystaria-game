extends Node
## The attic in the running world, under the HUD. Needs a display (xvfb-run on Linux).
##   godot --path . res://tests/capture_attic_world.tscn -- --out=/tmp/attic [--variant=night]
## Writes <out>_hud.png (hovering the furnace, HUD on top), <out>_flare.png (the forge's click
## flare and pulse) and <out>_pack.png (the chest opened home storage, pack and rack, over the room).

const WORLD := preload("res://world/world.tscn")


func _ready() -> void:
	var out := "user://attic"
	var variant := &"day"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--variant="):
			variant = StringName(arg.trim_prefix("--variant="))
	CraftSettings.persist = false
	AccessibilitySettings.persist = false
	CraftingFeature.reset_persistent()
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(SandboxMap.build(), &"sandbox")
	await _frames(3)
	var feature: CraftingFeature = world.features.get_node(^"Crafting")
	world.rascal.global_position = feature.props[0].global_position + Vector2(0, Grid.TILE_SIZE)
	world.camera.snap_to_target()
	await _frames(5)
	feature.open_attic()
	feature.attic.set_variant(variant)
	var view := feature.attic.view
	await _frames(3)
	_hover(view, Vector2(700, 520))
	await _frames(20)
	await _shot(out + "_hud.png")
	_hover(view, Vector2(735, 300))
	await _frames(20)
	view.activate(&"smelting")
	await get_tree().create_timer(0.1).timeout
	await _shot(out + "_flare.png")
	await get_tree().create_timer(0.8).timeout
	feature.close_screen()
	view.activate(&"storage")
	await get_tree().create_timer(0.8).timeout
	await _shot(out + "_pack.png")
	get_tree().quit()


func _hover(view: InteriorView, src: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = view.to_local_point(src)
	ev.relative = Vector2(3, 0)
	view._gui_input(ev)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("Saved ", path)
