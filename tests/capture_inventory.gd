extends Node
## Screenshots of the pack window (pack and character pages), a drag in progress with its drop
## highlight and load preview, the XP feed and the HUD load bar. Needs a display (xvfb-run).
##   godot --path . --resolution 1920x1080 res://tests/capture_inventory.tscn -- --out=/tmp/inv
## Saves <out>_pack.png, _drag.png, _heavy.png, _character.png and _feed.png.

var out := "user://inv"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	SurvivalFeature.reset_persistent_stats()
	MiningFeature.reset_persistent_xp()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(20)
	main.start_expedition(12345)
	await _frames(10)
	var world: World = main.world
	var ctx := world.context
	var inv := ctx.inventory
	inv.add(Defs.item(&"iron_ore"), 34)
	inv.add(Defs.item(&"coal"), 18)
	inv.add(Defs.item(&"trufula_root"), 6)
	CraftItems.add(inv, &"boughsteel_pickaxe", 1, CraftGrade.A)
	inv.move_stack_to(inv.shimmer, 0)
	# Stow the prospector so the pack shows a stowed tool.
	InventoryFeature.stow_belt_tool(ctx.tools, 1, inv)
	MiningFeature.persistent_xp = 160
	HeroSheet.get_persistent().progression.xp = 31
	var window := ctx.hud.inventory_window
	window.visible = true
	await _frames(10)
	await _shot("pack")

	# A drag in progress: the iron ore stack held over the first Shimmer... over an empty pack slot.
	var src := window.pack_buttons[1] as UiItemSlot
	for i in window.pack_buttons.size():
		var s := window.pack_buttons[i] as UiItemSlot
		if s.item == Defs.item(&"iron_ore"):
			src = s
			break
	var data: ItemDragData = src.drag_provider.call()
	src.force_drag(data, src.make_drag_ghost())
	src.dragging_from = true
	var target := window.shimmer_buttons[2] as UiItemSlot
	var to_window := get_tree().root.get_final_transform()
	var pos: Vector2 = to_window * (target.get_global_rect().get_center() + Vector2(6, 4))
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	Input.parse_input_event(ev)
	await _frames(6)
	Input.parse_input_event(ev)
	await _frames(6)
	await _shot("drag")
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	Input.parse_input_event(up)
	await _frames(6)

	# Heavy: lots of adamantite pushes the load into the overloaded tier.
	inv.add(Defs.item(&"adamantite_ore"), 220)
	# A weaker hero (only for this shot) so the same load reads as overloaded.
	HeroSheet.get_persistent().str_attr = 3.0
	ctx.carry_load.refresh_capacity()
	var away: Vector2 = to_window * Vector2(1900, 1000)
	ev.position = away
	ev.global_position = away
	Input.parse_input_event(ev)
	await _frames(10)
	await _shot("heavy")

	window.show_page(1)
	await _frames(10)
	await _shot("character")
	window.visible = false

	# XP feed: a mining gain and a combat gain.
	MiningFeature.persistent_xp += 12
	HeroSheet.get_persistent().progression.xp += 8
	await _frames(30)
	await _shot("feed")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s_%s.png" % [out, tag])
	print("saved ", "%s_%s.png" % [out, tag])
