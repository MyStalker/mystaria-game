extends Node
## Opens the start area, walks Rascal to the shop stall and opens it with a few crafted items in
## his pack, then saves screenshots (_stall, _screen with a buying preview, _filtered with the tool
## filter and a selling preview). Needs a display:
##   xvfb-run godot --path . res://tests/capture_shop.tscn -- --out=/tmp/shop

func _ready() -> void:
	var out := "/tmp/shop"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	ShopFeature.reset_persistent()
	CraftingFeature.reset_persistent()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	for i in 6:
		await get_tree().physics_frame
	var world: World = main.world
	var shop := world.features.get_node(^"Shop") as ShopFeature
	world.rascal.global_position = shop.stall.global_position + Vector2(0, Grid.TILE_SIZE)
	world.camera.snap_to_target()
	for i in 10:
		await get_tree().process_frame
	await _shot(out + "_stall.png")

	var inv := world.context.inventory
	CraftItems.add(inv, &"boughsteel_pickaxe", 1, CraftGrade.S)
	CraftItems.add(inv, &"boughsteel_pickaxe", 1, CraftGrade.B)
	CraftItems.add(inv, &"boughsteel_hammer", 1, CraftGrade.A)
	CraftItems.add(inv, &"boughsteel_billet", 2, CraftGrade.B)
	CraftItems.add(inv, &"boughsteel_billet", 1, CraftGrade.C)
	CraftItems.add(inv, &"coal", 6)
	CraftItems.add(inv, &"wooden_handle", 1)
	shop.open()
	await get_tree().process_frame
	shop.screen.sell_buttons[ShopState.key(&"boughsteel_pickaxe", CraftGrade.S)].pressed.emit()
	shop.screen.sell_buttons[ShopState.key(&"boughsteel_billet", CraftGrade.B)].pressed.emit()
	shop.screen.buy_buttons[ShopState.key(&"iron_ore", CraftGrade.NONE)].pressed.emit()
	shop.screen.set_quantity(3)
	shop.screen.preview_key(&"buy", ShopState.key(&"coal", CraftGrade.NONE))
	await _shot(out + "_screen.png")
	# The tool and graded filters, and the selling preview.
	shop.screen.filter_bar.set_active(&"tool", true)
	shop.screen.set_quantity(1)
	shop.screen.preview_key(&"sell", ShopState.key(&"boughsteel_pickaxe", CraftGrade.B))
	await _shot(out + "_filtered.png")
	get_tree().quit()


func _shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("Saved ", path)
