extends Control
## Plays the smelting minigame with the perfect scripted player for a while and saves a
## screenshot. Needs a display (on Linux CI: xvfb-run). Usage:
##   godot --path . res://tests/capture_smelting.tscn -- --out=/tmp/smelt.png [--kit=c --tier=low
##       --seconds=12 --pose=shovel|spill|scoop|brush|brush_left|hammer|cracked|none --size=1920x1080 --stage=WxH
##       --state=normal|cold|uneven|hot|cooling|pump|done --reduced --full --op=smelt|sinter]
## --op=sinter plays sintering (adamantite billets) on the same furnace instead.
## States only stage what the furnace looks like (they move coal or hold the heat the way play
## could); the art and effects read the simulation either way. --stage gives the minigame a
## smaller stage (a smaller viewport); --full fills the shovel; --reduced turns on reduced effects
## for this run only (the settings file is not touched). --pose=hammer drops a big lump in the
## middle of the bed, cracks it with one full blow and holds the coal hammer wound back over it;
## --pose=cracked lays lumps at each crack stage (whole, 1, 2, 3) with the hammer in hand.

func _ready() -> void:
	var out := "user://smelting.png"
	var kit := CraftGrade.C
	var tier := &"low"
	var seconds := 12.0
	var pose := "shovel"
	var state := "normal"
	var stage_size := Vector2.ZERO
	var full := false
	var op := &"smelt"
	AccessibilitySettings.persist = false
	AccessibilitySettings.reset()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--kit="):
			kit = maxi(CraftGrade.from_letter(arg.trim_prefix("--kit=")), CraftGrade.C)
		elif arg.begins_with("--tier="):
			tier = StringName(arg.trim_prefix("--tier="))
		elif arg.begins_with("--pose="):
			pose = arg.trim_prefix("--pose=")
		elif arg.begins_with("--seconds="):
			seconds = arg.trim_prefix("--seconds=").to_float()
		elif arg.begins_with("--state="):
			state = arg.trim_prefix("--state=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
		elif arg.begins_with("--stage="):
			var p := arg.trim_prefix("--stage=").split("x")
			stage_size = Vector2(p[0].to_int(), p[1].to_int())
		elif arg == "--reduced":
			AccessibilitySettings.set_reduced_effects(true)
		elif arg == "--full":
			full = true
		elif arg.begins_with("--op="):
			op = StringName(arg.trim_prefix("--op="))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage := Control.new()
	if stage_size == Vector2.ZERO:
		stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stage.offset_top = 100  # room for the step bar in the real crafting screen
	else:
		stage.position = Vector2(40, 100)
		stage.size = stage_size
	add_child(stage)
	var recipe := &"adamantite_billets" if op == &"sinter" else &"boughsteel_billets"
	var ctx := CraftBench.context(recipe, op, {"kit_grade": kit, "station_tier": tier, "seed": 7})
	var game := CraftBench.open(CraftMinigames.find(op).scene, ctx, stage) as SmeltingMinigame
	var view: SmeltingView = game._view
	if stage_size != Vector2.ZERO:
		game.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		game.size = stage_size
		view.size = stage_size
	var dt := 1.0 / 60.0
	while game.running and game.elapsed() < seconds:
		SmeltingBots.perfect(game, dt)
		game.advance(dt)
	game.stop_brush()
	# Some ash on the floor and a few falling, so the bed shows what it does.
	game.firebox.lay_ash(36)
	game.firebox.burn(0.1)
	match state:
		"cold":
			_settle(game, 1.5, game.cfg.display_min_temperature - 150.0)
		"hot":
			_settle(game, 0.8, game.band_max + 40.0)
		"uneven":
			for p in game.firebox.pieces:
				p.pos.x = minf(p.pos.x, 30.0)
				p.prev = p.pos
			_settle(game, 1.2, game.temperature)
		"cooling":
			# No pumps: the heat leaks away and the fire sinks.
			for i in 60 * 6:
				if not game.running:
					break
				game.advance(dt)
		"pump":
			_settle(game, 0.6, game.temperature)
			game.pump()
			for i in 9:
				game.advance(dt)
		"done":
			while game.running and game.elapsed() < 120.0:
				SmeltingBots.perfect(game, dt)
				game.advance(dt)
		_:
			_settle(game, 0.4, game.temperature)
	if pose == "brush" or pose == "brush_left":
		var left := pose == "brush_left"
		var y := game.firebox.height - 3.0
		var x0 := 84.0 if left else 16.0
		game.start_brush(Vector2(x0, y))
		for i in 14:
			game.move_brush(Vector2(x0 + (-i if left else i) * 0.6, y))
			game.advance(dt)
		view.pointer = view.to_screen(game.brush_anchor)
	elif pose == "hammer" or pose == "cracked":
		var box := game.firebox
		var lumps: Array[SmeltingFirebox.Piece] = []
		var spots := [50.0] if pose == "hammer" else [26.0, 42.0, 58.0, 74.0]
		for x: float in spots:
			lumps.append(box.add_piece(Vector2(x, 8.0), 0.55))
		for i in 60:
			box.step(dt)
		if pose == "hammer":
			# One full blow already landed: the lump is cracked; the next is being wound back.
			game.start_hammer(lumps[0].pos)
			for i in 40:
				game.advance(dt)
			game.release_hammer()
			for i in 20:
				game.advance(dt)
			game.start_hammer(lumps[0].pos)
			for i in 21:
				game.advance(dt)
			view.pointer = view.to_screen(lumps[0].pos + Vector2(0, -6))
		else:
			# Whole, then a third, two thirds and nearly all of the durability gone.
			for i in lumps.size():
				lumps[i].durability = lumps[i].durability_max * (1.0 - i * 0.3)
			game.set_hammer_in_hand(true)
			view.pointer = view.to_screen(lumps[3].pos + Vector2(0, -8))
	elif pose == "shovel" or pose == "spill" or pose == "scoop":
		# The physics shovel: carried down to the pile, filled, then (shovel) carried part-way to
		# the bed, (spill) jerked hard so coal flies off, or (scoop) left in the pile mid-scoop.
		var s := {}
		var sh := game.shovel
		var pile := Vector2(sh.pile_rect.get_center().x, sh.pile_rect.position.y + 4.0)
		for d in [Vector2(pile.x, game.cfg.bot_carry_y), pile]:
			for i in 300:
				if SmeltingBots._carry(game, s, d, dt, game.cfg.bot_carry_speed, game.cfg.bot_carry_accel):
					break
				game.advance(dt)
		game.start_scooping()
		for i in (240 if full or pose != "scoop" else 20):
			game.advance(dt)
			if not game.scooping:
				break
		if pose != "scoop":
			game.stop_scooping()
			var lift := Vector2(pile.x, game.cfg.bot_carry_y)
			for i in 300:
				if SmeltingBots._carry(game, s, lift, dt, game.cfg.bot_carry_speed, game.cfg.bot_carry_accel):
					break
				game.advance(dt)
			if pose == "shovel":
				for i in 48:
					SmeltingBots._carry(game, s, Vector2(30.0, game.cfg.bot_carry_y), dt, game.cfg.bot_carry_speed, game.cfg.bot_carry_accel)
					game.advance(dt)
			else:
				# A clumsy flick of the mouse toward the furnace and back, outside it, high enough that
				# the coal thrown off is seen falling to the floor. Stop while it is in the air.
				var high := Vector2(pile.x, 12.0)
				for i in 300:
					if SmeltingBots._carry(game, s, high, dt, game.cfg.bot_carry_speed, game.cfg.bot_carry_accel):
						break
					game.advance(dt)
				game.move_shovel(Vector2(-6.0, 12.0))
				for i in 12:
					game.advance(dt)
				game.move_shovel(high)
				var flying := 0
				var seen := 0
				for i in 120:
					game.advance(dt)
					flying = 0
					for p in sh.pieces:
						flying += 0 if p.on_blade else 1
					seen = seen + 1 if flying > 0 else 0
					if seen >= 6:
						break
				print("spill pose: %d on the blade, %d falling" % [sh.load_count(), flying])
		view.pointer = view.to_screen(sh.target)
	view.hover = view.hit(view.pointer) if pose != "none" else &""
	view.queue_redraw()
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("Saved ", out)
	get_tree().quit()


## Lets the fire run a moment with the heat held at `temp` and no play, so the effects settle on
## the staged state.
func _settle(game: SmeltingMinigame, seconds: float, temp: float) -> void:
	var t := 0.0
	while t < seconds and game.running:
		game.temperature = temp
		game.advance(1.0 / 60.0)
		t += 1.0 / 60.0
	game.temperature = temp
