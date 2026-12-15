extends TestCase

const MAIN := preload("res://scenes/main.tscn")


func test_main_scene_boots_hub() -> void:
	var ready_ctx: Array = []
	var cb := func(ctx: WorldContext) -> void: ready_ctx.append(ctx)
	Events.world_ready.connect(cb)
	var main := MAIN.instantiate()
	add_child(main)
	await physics_frames(5)
	Events.world_ready.disconnect(cb)
	check_eq(ready_ctx.size(), 1, "world_ready emitted once")
	if ready_ctx.size() == 1:
		var ctx: WorldContext = ready_ctx[0]
		check_eq(ctx.kind, &"hub", "the game starts in the test hub")
		check(ctx.rascal != null and ctx.inventory != null and ctx.hud != null, "context populated")
		var tile := ctx.terrain_view.layer.get_cell_atlas_coords(Vector2i(0, 0))
		check_eq(tile.x, Defs.terrain_index(&"stone"), "tile layer mirrors map")
		check_eq(ctx.terrain_view.layer.get_cell_atlas_coords(Vector2i(-1, -1)).x, Defs.terrain_index(&"bedrock"), "bedrock rim painted")
	main.queue_free()


func test_debug_flags_default_off() -> void:
	for f in DebugFlags.FLAGS:
		check(not DebugFlags.is_on(f), "%s off by default" % f)
