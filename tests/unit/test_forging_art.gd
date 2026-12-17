extends TestCase
## The painted anvil set on the forging view (S09-forging): the 14x8 work grid sits on the anvil's
## flat face, clicks still map to the same cells, and the art changes nothing the game decides.

const DEF := preload("res://features/crafting/minigames/forging/minigame.tres")


func _open(stage: Vector2) -> ForgingMinigame:
	var ctx := CraftBench.context(&"boughsteel_pickaxe", &"forge", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": 7})
	var game := CraftBench.open(DEF.scene, ctx, self) as ForgingMinigame
	game.size = stage
	game._relayout()
	return game


## The anvil face in screen space, from the painted anvil's placement.
func _face(game: ForgingMinigame) -> Rect2:
	var art: Rect2 = game._layout.anvil_art
	var tex := UiTheme.tex(UiTokens.FORGE_ANVIL)
	var k := art.size.x / tex.get_width()
	return Rect2(art.position + UiTokens.FORGE_ANVIL_FACE.position * k, UiTokens.FORGE_ANVIL_FACE.size * k)


func test_grid_sits_on_the_anvil_face_at_every_stage() -> void:
	check(UiTheme.tex(UiTokens.FORGE_ANVIL) != null, "the approved anvil is imported")
	for stage in [Vector2(1920, 1080), Vector2(1920, 980), Vector2(1280, 720), Vector2(1280, 620)]:
		var game := _open(stage)
		var cell: float = game._layout.cell
		var grid := Rect2(game._layout.origin, Vector2(game.wp.columns, game.wp.rows) * cell)
		var face := _face(game).grow(1.0)
		check(face.encloses(grid), "the 14x8 grid lies on the face at %s" % stage)
		check(grid.size.x >= face.size.x - 2.0 * cell, "and fills its width at %s" % stage)
		var art: Rect2 = game._layout.anvil_art
		check(Rect2(Vector2.ZERO, stage).encloses(art), "the whole anvil is on screen at %s" % stage)
		check(not art.intersects(game._layout.rack), "the anvil clears the tool rack at %s" % stage)
		check(not art.intersects(game._layout.forge), "and the forge at %s" % stage)
		for i in game.slots.size():
			check(Rect2(Vector2.ZERO, stage).encloses(game._rack_slot_rect(i)), "rack slot %d is on screen at %s" % [i + 1, stage])
		game.queue_free()


func test_clicks_map_to_the_same_cells() -> void:
	var game := _open(Vector2(1920, 1080))
	for g in [Vector2(0.5, 0.5), Vector2(13.5, 7.5), Vector2(5.2, 3.5)]:
		check(game.screen_to_grid(game.grid_to_screen(g)).is_equal_approx(g), "grid %s round-trips through the screen" % g)
		check(game._on_anvil(game.grid_to_screen(g)), "and counts as on the anvil")
	game.queue_free()


func test_art_changes_nothing_the_game_decides() -> void:
	# The same scripted play at two stage sizes (two anvil scales) gives the same piece.
	var results := []
	for stage in [Vector2(1920, 1080), Vector2(1280, 620)]:
		var game := _open(stage)
		var player := ForgingBots.perfect()
		for i in 600:
			player.call(game, 1.0 / 60.0)
			game.advance(1.0 / 60.0)
		results.append([game.blows, snappedf(game.wp.match_ratio(), 0.0001), snappedf(game.temperature, 0.01)])
		game.queue_free()
	check_eq(results[0], results[1], "blows, match and heat are the same at both sizes")


func test_morries_registered_cells_and_finished_silhouettes() -> void:
	var art := preload("res://features/crafting/minigames/forging/forging_art.gd")
	for shape in [&"hammer_head", &"chisel", &"shovel_blade", &"tongs"]:
		var reg: Texture2D = art.registered(shape)
		check(reg != null and reg.get_size() == Vector2(448, 256), "%s has registered paint on the 14x8 grid (32 px cells)" % shape)
		check(art.registered_state(shape, &"hot") != null and art.registered_state(shape, &"warming") != null, "and its heat states")
	check(art.registered(&"pickaxe_head") == null, "the crescent keeps its approved piece art, not the old stepped paint")
	# Done lifts the piece off the grid as its finished silhouette; nothing the game decides changes.
	var ctx := CraftBench.context(&"adamantite_hammer", &"forge", {"kit_grade": CraftGrade.S, "station_tier": &"high", "seed": 7})
	var game := CraftBench.open(DEF.scene, ctx, self) as ForgingMinigame
	game.size = Vector2(1920, 1080)
	check_eq(game.release_item_id(), &"adamantite_hammer_head", "the step's own output names the silhouette")
	check(game.release_texture() != null, "the Adamantite hammer head has its finished silhouette")
	check(not game.showing_release(), "while forging the piece stays on the grid")
	var player := ForgingBots.perfect()
	for i in 7200:
		if not game.running:
			break
		player.call(game, 1.0 / 60.0)
		game.advance(1.0 / 60.0)
	check(not game.running and not game.result.failed, "the perfect player finishes the head")
	check(game.showing_release(), "after Done the finished silhouette is shown")
	var hot := game.release_temperature()
	game._release_seconds = 30.0
	check(game.release_temperature() < hot, "and it keeps cooling on screen (looks only)")
	game.queue_free()
