extends Node
## Screenshots of the forging minigame. Needs a display; on Linux use xvfb-run.
##   godot --path . res://tests/capture_forging.tscn -- --out=/tmp/forging
## Writes <out>_sway.png (grade C tools mid-piece: the marker on its figure 8), <out>_charge.png
## (charge bar in the sweet spot), <out>_overcharge.png (held to full: the hammer rattles),
## <out>_tongs.png
## (Space held, the tongs halfway to the fire) and <out>_strain.png (strain past its limit) and <out>_cast-start.png (a cast pick head on the anvil).
## --size=WxH sets the window (default 1280x720); the stage is the logical viewport it gives,
## or --stage=WxH (a smaller crafting stage, e.g. 1280x620).
## --art writes the painted-art set instead (Morrie, Dec 17): <out>_idle.png (a Boughsteel hammer
## head billet on the registered grid), <out>_active.png (mid-forge, charging), <out>_warning.png
## (strain past its limit: the stopwatch's warning face), <out>_tongs.png (the piece in the tongs),
## <out>_released-<item>.png (Done pressed: the finished silhouette, for the hammer head, the
## Adamantite hammer head, the shovel blade and the crescent pick head) and <out>_crescent.png.

const DEF := preload("res://features/crafting/minigames/forging/minigame.tres")

var stage := Vector2(1280, 720)
var stage_override := Vector2.ZERO


func _ready() -> void:
	var out := "user://forging"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var parts := arg.trim_prefix("--size=").split("x")
			stage = Vector2(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--stage="):
			var sp := arg.trim_prefix("--stage=").split("x")
			stage_override = Vector2(int(sp[0]), int(sp[1]))
	get_window().size = Vector2i(stage)
	await _frames(2)
	# The stage is the logical viewport (the project stretches from its 1920x1080 base).
	stage = get_viewport().get_visible_rect().size if stage_override == Vector2.ZERO else stage_override
	print("stage ", stage)
	if "--art" in OS.get_cmdline_user_args():
		await _art_set(out)
		get_tree().quit()
		return
	var game := _open(CraftGrade.C, &"low")
	# Play a few seconds with the flawless scripted player, then hold the aim on a lump.
	var player := ForgingBots.perfect()
	for i in 360:
		player.call(game, 1.0 / 60.0)
		game.advance(1.0 / 60.0)
	game.release_forge()
	game.hammer.cancel()
	_run(game, 1.2)
	game.aim_at_cell(Vector2i(5, 3), Vector2i.UP, 0.3)
	_run(game, 0.4)
	await _frames(3)
	_shot(out + "_sway.png")

	game.begin_charge()
	_run(game, game.hammer.seconds_to(game.hammer.sweet_centre))
	await _frames(3)
	_shot(out + "_charge.png")
	_run(game, game.charge_seconds())
	await _frames(3)
	_shot(out + "_overcharge.png")
	game.hammer.cancel()

	game.hold_forge()
	_run(game, 0.5)
	await _frames(3)
	_shot(out + "_tongs.png")

	_run(game, 0.5 + 0.85 * game.cfg.strain_full_seconds)
	await _frames(3)
	_shot(out + "_strain.png")
	game.queue_free()

	# A pick head cast in its own mould: the forge starts from the cast shape.
	var ctx := CraftBench.context(&"boughsteel_pickaxe", &"forge", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": 7})
	ctx.inputs = [{"item_id": &"boughsteel_pick_head_casting", "qty": 1, "grade": CraftGrade.B}]
	var cast := CraftBench.open(DEF.scene, ctx, self) as ForgingMinigame
	cast.size = stage
	cast.aim_at_cell(Vector2i(6, 3), Vector2i.UP, 0.3)
	_run(cast, 0.3)
	await _frames(3)
	_shot(out + "_cast-start.png")
	get_tree().quit()


func _open(kit: int, tier: StringName, recipe: StringName = &"boughsteel_pickaxe") -> ForgingMinigame:
	var ctx := CraftBench.context(recipe, &"forge", {"kit_grade": kit, "station_tier": tier, "seed": 7})
	var game := CraftBench.open(DEF.scene, ctx, self) as ForgingMinigame
	game.size = stage
	return game


func _run(game: ForgingMinigame, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		game.advance(1.0 / 60.0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Saved ", path)


func _play(game: ForgingMinigame, seconds: float) -> void:
	var player := ForgingBots.perfect()
	for i in roundi(seconds * 60.0):
		if not game.running:
			return
		player.call(game, 1.0 / 60.0)
		game.advance(1.0 / 60.0)


func _art_set(out: String) -> void:
	var game := _open(CraftGrade.B, &"high", &"boughsteel_hammer")
	await _frames(3)
	_shot(out + "_idle.png")
	_play(game, 4.0)
	game.release_forge()
	game.hammer.cancel()
	_run(game, 1.2)
	game.aim_at_cell(Vector2i(6, 3), Vector2i.LEFT, 0.3)
	game.begin_charge()
	_run(game, game.hammer.seconds_to(game.hammer.sweet_centre))
	await _frames(3)
	_shot(out + "_active.png")
	game.hammer.cancel()
	game.hold_forge()
	_run(game, 0.5)
	await _frames(3)
	_shot(out + "_tongs.png")
	_run(game, 0.5 + 0.95 * game.cfg.strain_full_seconds)
	game.release_forge()
	_run(game, game.tongs_seconds() + 0.1)
	await _frames(3)
	print("warning strain ", game.strain)
	_shot(out + "_warning.png")
	game.queue_free()
	for recipe in [&"boughsteel_hammer", &"adamantite_hammer", &"boughsteel_shovel", &"boughsteel_pickaxe"]:
		var g := _open(CraftGrade.S, &"high", recipe)
		if recipe == &"boughsteel_pickaxe":
			g.queue_free()
			var ctx := CraftBench.context(recipe, &"forge", {"kit_grade": CraftGrade.S, "station_tier": &"high", "seed": 7})
			ctx.inputs = [{"item_id": &"boughsteel_pick_head_casting", "qty": 1, "grade": CraftGrade.S}]
			g = CraftBench.open(DEF.scene, ctx, self) as ForgingMinigame
			g.size = stage
			_play(g, 3.0)
			g.aim_at(Vector2(-10, -10))
			await _frames(3)
			_shot(out + "_crescent.png")
		_play(g, 120.0)
		if g.running:
			g.finish()
		await _frames(20)
		print(recipe, " released ", g.showing_release(), " match ", g.wp.match_ratio())
		_shot(out + "_released-%s.png" % g.release_item_id())
		if recipe == &"adamantite_hammer":
			# A minute later on the frame clock: cooled to its painted (approved) colour.
			g._release_seconds = 60.0
			g.queue_redraw()
			await _frames(3)
			_shot(out + "_released-%s-cooled.png" % g.release_item_id())
		g.queue_free()
		await _frames(2)
