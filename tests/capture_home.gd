extends Node
## The attic's home screens over the room (N04; needs a display, xvfb-run on Linux):
##   <out>_bed.png      hovering the bed: its caption previews what sleeping restores
##   <out>_dark.png     clicking the bed: the room faded to black
##   <out>_slept.png    back from the fade: the rest message, values now full
##   <out>_storage.png  home storage: the pack beside the workshop rack
##   godot --path . res://tests/capture_home.tscn -- --out=/tmp/home.png [--size=1920x1080] [--variant=night]

const WORLD := preload("res://world/world.tscn")


func _ready() -> void:
	var out := "user://home.png"
	var variant := &"day"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
		elif arg.begins_with("--variant="):
			variant = StringName(arg.trim_prefix("--variant="))
	CraftSettings.persist = false
	AccessibilitySettings.persist = false
	HotbarState.persist = false
	CraftingFeature.reset_persistent()
	SurvivalFeature.reset_persistent_stats()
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
	var survival := get_tree().get_first_node_in_group(&"player_stats")
	survival.stats.health = survival.stats.config.max_health * 0.3
	survival.stats.mana = survival.stats.config.max_mana * 0.2
	survival.stats.sprint_reserve = 0.0
	feature.attic.view.focus_object(&"bed")
	await _frames(10)
	await _shot(out.get_basename() + "_bed.png")
	feature.attic.view.activated.emit(&"bed")
	var lengths: Vector3 = feature.attic.sleep_lengths()
	feature.attic.advance_sleep(lengths.x + lengths.y * 0.5)
	await _frames(2)
	await _shot(out.get_basename() + "_dark.png")
	feature.attic.advance_sleep(lengths.y + lengths.z + 0.1)
	await _frames(5)
	await _shot(out.get_basename() + "_slept.png")
	var ctx := world.context
	ctx.inventory.add(Defs.item(&"trail_bread"), 4)
	ctx.inventory.add(Defs.item(&"rope"), 2)
	ctx.inventory.add(Defs.item(&"healing_draught"), 1)
	feature.attic.view.activated.emit(&"storage")
	await _frames(10)
	await _shot(out.get_basename() + "_storage.png")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
