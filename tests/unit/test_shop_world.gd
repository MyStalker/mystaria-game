extends TestCase
## The stall in the running start area: placement, the E prompt, the screen, buying and selling
## through its buttons, and the stall staying away from the start area elsewhere.

const WORLD := preload("res://world/world.tscn")

var world: World


func _make_world(kind: StringName = &"sandbox") -> World:
	SurvivalFeature.reset_persistent_stats()
	ShopFeature.reset_persistent()
	CraftingFeature.reset_persistent()
	world = WORLD.instantiate()
	add_child(world)
	world.start(SandboxMap.build(), kind)
	return world


func _feature() -> ShopFeature:
	return world.features.get_node_or_null(^"Shop") as ShopFeature


func test_stall_is_placed_in_the_start_area() -> void:
	_make_world()
	await physics_frames(3)
	var f := _feature()
	check(f != null, "shop feature present in the start area")
	if f == null:
		world.queue_free()
		return
	check(f.stall != null and f.stall.is_inside_tree(), "stall placed")
	if f.stall == null:
		world.queue_free()
		return
	var spawn := Grid.cell_to_world(world.context.terrain.metadata["spawn_cell"])
	var d := f.stall.global_position.distance_to(spawn) / Grid.TILE_SIZE
	check(d >= 3.0 and d <= 10.0, "stall 3 to 10 tiles from the start (%.1f)" % d)
	check(not world.context.terrain.is_solid(Grid.world_to_cell(f.stall.global_position)), "on open ground")
	var keep := (f.config.use_range_tiles + 2.0) * Grid.TILE_SIZE
	for n in world.get_node(^"Props").get_children():
		if n is HomeBed or n is TrailSign or n is CraftStationProp:
			check(n.global_position.distance_to(f.stall.global_position) > keep,
				"%s is clear of the stall" % n.name)
	check_near(f.shop.progress.silver, 10.0, 0.001, "starting silver paid")
	world.queue_free()


func test_no_stall_underground() -> void:
	_make_world(&"underground")
	await physics_frames(2)
	check(_feature() == null, "no stall in a cave")
	world.queue_free()


func test_screen_buys_and_sells_through_its_buttons() -> void:
	_make_world()
	await physics_frames(3)
	var f := _feature()
	if f == null or f.stall == null:
		check(false, "stall missing")
		world.queue_free()
		return
	world.rascal.global_position = f.stall.global_position + Vector2(0, Grid.TILE_SIZE)
	await physics_frames(1)
	await get_tree().process_frame
	await get_tree().process_frame
	check(f.stall_in_range(), "standing at the stall")
	check(f._prompt.visible and f._prompt.text.begins_with("E: Mel's stall"), "E prompt shown")
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	f._unhandled_input(press)
	check(f.is_open(), "E opens the stall screen")
	check(not world.rascal.input_enabled, "Rascal stands still while shopping")
	await get_tree().process_frame
	var s := f.screen
	var key := ShopState.key(&"wooden_handle", CraftGrade.NONE)
	check(s.buy_buttons.has(key), "handles on the buy list")
	if s.buy_buttons.has(key):
		s.buy_buttons[key].pressed.emit()
	check_eq(CraftItems.count(world.context.inventory, &"wooden_handle"), 1, "bought one handle")
	check_near(f.shop.progress.silver, 6.0, 0.001, "for 4 silver")
	check(s.buy_buttons[ShopState.key(&"iron_ore", CraftGrade.NONE)].disabled,
		"25-silver iron ore cannot be bought with 6")
	check(s.buy_buttons.has(ShopState.key(&"boughsteel_pickaxe", CraftGrade.A)), "an A pickaxe is offered")
	CraftItems.add(world.context.inventory, &"boughsteel_pickaxe", 1, CraftGrade.A)
	await get_tree().process_frame
	var sell_key := ShopState.key(&"boughsteel_pickaxe", CraftGrade.A)
	check(s.sell_buttons.has(sell_key), "the A pickaxe is on the sell list")
	if s.sell_buttons.has(sell_key):
		s.sell_buttons[sell_key].pressed.emit()
	check_near(f.shop.progress.silver, 66.0, 0.001, "sold the A pickaxe for 60")
	check_eq(CraftItems.count(world.context.inventory, &"boughsteel_pickaxe"), 0, "pickaxe gone")
	f._unhandled_input(press)
	check(not f.is_open(), "E closes it again")
	check(world.rascal.input_enabled, "Rascal can move again")
	world.queue_free()


func test_silver_and_stock_survive_map_changes() -> void:
	_make_world()
	await physics_frames(3)
	var f := _feature()
	f.shop.buy(&"wooden_handle", 1)
	f.shop.buy(&"wooden_handle", 1, CraftGrade.NONE)
	var silver := f.shop.progress.silver
	world.queue_free()
	await get_tree().process_frame
	# Back in a new start area without an expedition: no restock, no second starting silver.
	SurvivalFeature.reset_persistent_stats()
	world = WORLD.instantiate()
	add_child(world)
	world.start(SandboxMap.build(), &"sandbox")
	await physics_frames(2)
	f = _feature()
	check_near(f.shop.progress.silver, silver, 0.001, "silver kept, starting silver not paid twice")
	check_near(silver, 2.0, 0.001, "two handles bought from the starting 10")
	world.queue_free()
	ShopFeature.reset_persistent()
