extends Node
## The attic smithy flow (Stalker, 2026-12-15), in the running world. Needs a display (xvfb-run):
##   godot --path . res://tests/capture_attic_smithy.tscn -- --out=/tmp/smithy [--size=1920x1080] [--variant=day|night]
## Writes, with <out> as the prefix:
##   _door.png      the workshop door with its anvil sign beside Rascal's home (E prompt)
##   _near.png      the cursor near the bed: the light leans toward it
##   _on.png        the cursor on the bed: the even, round glow, with the sleep preview caption
##   _pulse.png     the click on the chest: the light's pulse
##   _sleep.png     sleeping: the fade at its darkest is plain black, so this is mid-fade
##   _storage.png   home storage after a right click, a shift + right click and a drag
##   _menu.png      the Blacksmithing menu over the room (the forge was clicked)
##   _work.png      mid-craft: the step strip with three graded steps, the arrow on the anvil
##   _finished.png  the pickaxe made: Continue crafting or Exit

const WORLD := preload("res://world/world.tscn")

var feature: CraftingFeature


func _ready() -> void:
	var out := "user://smithy"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
		elif arg.begins_with("--variant="):
			AtticScreen.variant_choice = StringName(arg.trim_prefix("--variant="))
	CraftSettings.persist = false
	AccessibilitySettings.persist = false
	HotbarState.persist = false
	CraftMinigames.force_stand_in = true
	CraftingFeature.reset_persistent()
	SurvivalFeature.reset_persistent_stats()
	var world: World = WORLD.instantiate()
	add_child(world)
	world.start(SandboxMap.build(), &"sandbox")
	await _frames(3)
	feature = world.features.get_node(^"Crafting")
	world.rascal.global_position = feature.door.global_position + Vector2(0, Grid.TILE_SIZE)
	world.camera.snap_to_target()
	await _frames(20)
	await _shot(out + "_door.png")

	var survival := get_tree().get_first_node_in_group(&"player_stats")
	survival.stats.health = survival.stats.max_health() * 0.4
	survival.stats.mana = survival.stats.max_mana() * 0.25
	feature.open_attic()
	var attic := feature.attic
	var view := attic.view
	await _frames(3)
	_hover(view, Vector2(735, 300))  # just above the bed's headboard, outside it
	await _frames(20)
	await _shot(out + "_near.png")
	_hover(view, Vector2(793, 407))  # on the bed
	await _frames(20)
	await _shot(out + "_on.png")
	_hover(view, Vector2(303, 659))
	await _frames(20)
	view.activate(&"storage")
	await get_tree().create_timer(0.12).timeout
	await _shot(out + "_pulse.png")
	await get_tree().create_timer(0.6).timeout
	attic.storage_window.close()
	await _frames(3)
	view.activated.emit(&"bed")
	attic.advance_sleep(attic.sleep_lengths().x * 0.6)
	await _frames(2)
	await _shot(out + "_sleep.png")
	attic.advance_sleep(10.0)
	await _frames(3)

	var pack := world.context.inventory
	pack.add(Defs.item(&"trail_bread"), 5)
	pack.add(Defs.item(&"rope"), 3)
	CraftItems.add(pack, &"iron_ore", 20)
	CraftItems.add(pack, &"coal", 8)
	CraftItems.add(pack, &"wooden_handle", 2)
	view.activated.emit(&"storage")
	await _frames(5)
	var win := attic.storage_window
	var bread := pack.slots.find(pack.slots.filter(func(s: Variant) -> bool: return s != null and s.item == Defs.item(&"trail_bread"))[0])
	win.right_click(pack, bread, false)
	var rope := pack.slots.find(pack.slots.filter(func(s: Variant) -> bool: return s != null and s.item == Defs.item(&"rope"))[0])
	win.right_click(pack, rope, true)
	var drag := ItemDragData.from_slot(&"pack", pack, bread)
	win._drop(drag, CraftingFeature.workshop().rack, CraftingFeature.workshop().rack.slots.find(null))
	await _frames(5)
	await _shot(out + "_storage.png")
	win.close()
	await _frames(3)

	view.activated.emit(&"smelting")
	await _frames(6)
	await _shot(out + "_menu.png")
	feature.screen._on_craft(&"boughsteel_pickaxe", 1)
	await _frames(3)
	for s in [[1.0, 1.0], [0.8, 0.8], [0.6, 0.6]]:
		await _play_step(attic, s[0], s[1])
	_hover(view, Vector2(1417, 733))
	await _frames(20)
	await _shot(out + "_work.png")
	for s in [[1.0, 1.0], [0.9, 0.9], [1.0, 1.0]]:
		await _play_step(attic, s[0], s[1])
	await _frames(6)
	await _shot(out + "_finished.png")
	get_tree().quit()


func _play_step(attic: AtticScreen, speed: float, precision: float) -> void:
	attic.view.activated.emit(attic.work_target)
	await _frames(2)
	var game := feature.screen._minigame as CraftStandInMinigame
	if game == null:
		push_warning("no minigame")
		return
	game.speed_value = speed
	game.precision_value = precision
	game.submit()
	await _frames(3)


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
