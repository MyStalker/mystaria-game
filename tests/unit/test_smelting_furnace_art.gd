extends TestCase
## The painted furnace pack in the smelting minigame (SmeltingFurnaceArt, SmeltingView): the
## layers register with the manifest, the simulation's regions sit inside the painted chamber
## and fuel bed, the front pieces never cover coal or ash, and the minigame plays exactly as it
## did with the all-shapes furnace.

const DEF := preload("res://features/crafting/minigames/smelting/minigame.tres")


func _open(art: bool) -> SmeltingMinigame:
	SmeltingView.furnace_art_enabled = art
	var stage := Control.new()
	stage.size = Vector2(1920, 980)
	add_child(stage)
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": 7})
	var game := CraftBench.open(DEF.scene, ctx, stage) as SmeltingMinigame
	game._view.size = stage.size
	game._view._place_art()
	return game


func test_layers_match_the_manifest() -> void:
	check(SmeltingFurnaceArt.available(), "the pack is in the project")
	var art := SmeltingFurnaceArt.new()
	check_eq(Vector2(art.frame.get_size()), SmeltingFurnaceArt.MASTER, "the frame keeps the full master canvas")
	check_eq(Vector2(art.chamber_back.get_size()), SmeltingFurnaceArt.UPPER.size, "chamber back = upper region")
	check_eq(Vector2(art.fuelbed_back.get_size()), SmeltingFurnaceArt.LOWER.size, "fuel bed back = lower region")
	check_eq(art.divider.get_size(), Vector2(883, 46), "divider size")
	check_eq(art.lip.get_size(), Vector2(861, 49), "lip size")
	check_eq(SmeltingFurnaceArt.DIVIDER_ORIGIN.y + art.divider.get_size().y, SmeltingFurnaceArt.LOWER.position.y, "the divider ends where the fuel bed begins")
	check_eq(SmeltingFurnaceArt.LIP_ORIGIN.y, SmeltingFurnaceArt.LOWER.end.y, "the lip starts where the fuel bed ends")
	art.free()


func test_simulation_sits_in_the_painted_regions() -> void:
	var game := _open(true)
	var view: SmeltingView = game._view
	check(view.has_art(), "the painted furnace is drawn")
	var bed := view._art.to_view_rect(SmeltingFurnaceArt.LOWER)
	var fb := view.firebox_rect()
	check(bed.grow(0.5).encloses(fb), "the fire bed lies inside the painted fuel bed")
	check_near(fb.end.y, bed.end.y, 0.5, "on its floor")
	check_near(fb.size.x / fb.size.y, game.firebox.width / game.firebox.height, 0.001, "keeping the firebox's proportions")
	var divider := Rect2(view._art.to_view(SmeltingFurnaceArt.DIVIDER_ORIGIN), view._art.divider.get_size() * view._art.scale.x)
	var lip := Rect2(view._art.to_view(SmeltingFurnaceArt.LIP_ORIGIN), view._art.lip.get_size() * view._art.scale.x)
	check(divider.end.y <= fb.position.y + 0.5, "the divider does not cover the coal")
	check(lip.position.y >= fb.end.y - 0.5, "the lip does not cover the lowest ash")
	check(view._art.to_view_rect(SmeltingFurnaceArt.UPPER).encloses(view.chamber_rect()), "the crucible chamber is the painted upper chamber")
	var inlet := view._art.to_view(SmeltingFurnaceArt.BELLOWS_INLET)
	check_near(view.bellows_rect().get_center().y, inlet.y, 0.5, "the bellows line up with the painted inlet")
	check(view.bellows_rect().end.x < inlet.x, "and stay left of it")
	check(view.art_rect().end.x < view.thermo_rect().position.x, "the furnace clears the thermometer")
	game.get_parent().queue_free()
	SmeltingView.furnace_art_enabled = true


func test_art_changes_nothing_about_play() -> void:
	var scores := []
	for art in [true, false]:
		var game := _open(art)
		var result := CraftBench.play(game, SmeltingBots.perfect)
		scores.append([result.precision_score, result.speed_score, result.failed])
		game.get_parent().queue_free()
	check_eq(scores[0], scores[1], "the same play scores the same with and without the painted furnace")
	SmeltingView.furnace_art_enabled = true


func test_firelight_follows_the_fire() -> void:
	var art := SmeltingFurnaceArt.new()
	art.set_fire(Color("f08a24"), 0.0, 0.0, 0.0, 0.0)
	var cold := art.modulate_at(Vector2(543, 1371))
	art.set_fire(Color("f08a24"), 1.0, 1.0, 1.0, 1.0)
	var hot := art.modulate_at(Vector2(543, 1371))
	check(hot.r > cold.r + 0.2, "a strong fire lights the lip")
	check(cold.r >= SmeltingFurnaceArt.AMBIENT - 0.001 and cold.r < 1.2, "a cold furnace stays readable, not dark")
	art.set_fire(Color("f08a24"), 1.0, 1.0, 0.0, 0.5)
	var left := art.modulate_at(Vector2(250, 1371))
	var right := art.modulate_at(Vector2(840, 1371))
	check(left.r > right.r, "coal piled left lights the left side more")
	art.free()
