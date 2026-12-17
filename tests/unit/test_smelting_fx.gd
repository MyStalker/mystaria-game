extends TestCase
## The smelting forge's fire effects and painted props (SmeltingFx, SmeltingView; acceptance tests
## in docs/SMELTING_FORGE_VFX_HANDOFF.md). The effects read the simulation only: these checks drive
## the fire by setting the furnace's state, then look at what the effects do.

const DEF := preload("res://features/crafting/minigames/smelting/minigame.tres")


func _open(practice := true, seed := 7) -> SmeltingMinigame:
	SmeltingView.furnace_art_enabled = true
	AccessibilitySettings.reset()
	var stage := Control.new()
	stage.size = Vector2(1920, 980)
	add_child(stage)
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": seed})
	ctx.practice = practice
	var game := CraftBench.open(DEF.scene, ctx, stage) as SmeltingMinigame
	game._view.size = stage.size
	game._view._place_art()
	return game


func _close(game: SmeltingMinigame) -> void:
	game.get_parent().queue_free()
	AccessibilitySettings.reset()


## Steps only the effects (not the simulation) for `seconds`, the furnace held at `temp`.
func _run_fx(game: SmeltingMinigame, seconds: float, temp: float) -> void:
	game.temperature = temp
	var t := 0.0
	while t < seconds:
		game._view.fx.step(1.0 / 60.0)
		t += 1.0 / 60.0


func _hot(game: SmeltingMinigame) -> float:
	return game.band_max


func test_cold_bed_has_no_flames() -> void:
	var game := _open()
	var fx: SmeltingFx = game._view.fx
	check(fx != null, "the painted furnace runs the fire effects")
	check(game.firebox.pieces.size() > 0, "the starting bed has coal")
	_run_fx(game, 2.0, fx.tuning.cold_temperature - 100.0)
	check_eq(fx.count(SmeltingFx.FLAME), 0, "no flame particles over a cold bed")
	for s in fx.shared:
		check(s.alpha <= 0.01, "no shared flame over a cold bed")
	_close(game)


func test_every_burning_coal_has_its_own_flame() -> void:
	var game := _open()
	var fx: SmeltingFx = game._view.fx
	fx.plume = false  # the separate flames, still used with reduced effects
	_run_fx(game, 2.0, _hot(game))
	for p in game.firebox.pieces:
		check(fx.flames_on(p) > 0, "each burning coal emits its own flames")
	# Attached: a flame's position is relative to its coal, so it moves with it.
	var piece: SmeltingFirebox.Piece = game.firebox.pieces[0]
	var flame: SmeltingFx.Particle = null
	for q in fx.particles:
		if q.kind == SmeltingFx.FLAME and q.coal == piece:
			flame = q
	check(flame != null and flame.pos.length() < piece.r * 6.0, "the flame sits on its coal")
	var anchor: Vector2 = fx.coals[piece].last_pos + flame.pos
	piece.pos += Vector2(10, 0)
	fx.step(1.0 / 60.0)
	check(fx.coals[piece].last_pos + flame.pos - anchor > Vector2(9.0, -5.0), "and follows it when the coal moves")
	_close(game)


func test_shared_flames_stand_in_the_gaps() -> void:
	var game := _open()
	var fx: SmeltingFx = game._view.fx
	var box := game.firebox
	box.pieces.clear()
	for x in [15.0, 20.0, 25.0, 75.0, 80.0, 85.0]:
		box.add_piece(Vector2(x, box.height - 5.0), 0.3)
	var targets := fx.shared_targets()
	check(targets.size() >= 1, "shared flames stand somewhere")
	check(targets[0] > 30.0 and targets[targets.size() - 1] < 70.0 or targets.has(50.0), "the widest gap gets a shared flame")
	var widest := false
	for t in targets:
		if absf(t - 50.0) < 0.01:
			widest = true
	check(widest, "in the middle of the gap between the two coal groups")
	_run_fx(game, 3.0, _hot(game))
	var lit := 0
	for s in fx.shared:
		if s.alpha > 0.1:
			lit += 1
	check(lit >= 1 and lit <= fx.tuning.shared_count, "two or three shared flames, not a wall of fire")
	# Not in unison: each has its own phase and period.
	check(fx.shared[0].phase != fx.shared[1].phase or fx.shared[0].period != fx.shared[1].period, "shared flames move independently")
	_close(game)


func test_more_heat_more_fire() -> void:
	var game := _open()
	var fx: SmeltingFx = game._view.fx
	fx.plume = false  # the separate flames, still used with reduced effects
	_run_fx(game, 2.0, fx.tuning.cold_temperature + 120.0)
	var low_heat: float = fx.coals[game.firebox.pieces[0]].heat
	var low_size := 0.0
	for p in fx.particles:
		if p.kind == SmeltingFx.FLAME:
			low_size = maxf(low_size, p.size)
	_run_fx(game, 2.0, _hot(game))
	var high_size := 0.0
	for p in fx.particles:
		if p.kind == SmeltingFx.FLAME:
			high_size = maxf(high_size, p.size)
	check(fx.coals[game.firebox.pieces[0]].heat > low_heat, "a hotter furnace makes hotter coals")
	check(high_size > low_size, "and taller flames")
	_close(game)


func test_pump_compresses_gusts_and_recovers() -> void:
	var game := _open()
	var fx: SmeltingFx = game._view.fx
	var view: SmeltingView = game._view
	check_near(view.bellows_squeeze(), 0.0, 0.001, "bellows at rest")
	check(not view.bellows_art_xform().is_empty(), "the painted bellows are drawn")
	var xf := view.bellows_art_xform()
	var nozzle_before: Vector2 = xf[0] + UiTokens.SMELT_BELLOWS_NOZZLE * float(xf[1])
	check(game.pump(), "pumped")
	for i in 10:
		game.advance(1.0 / 60.0)
	check(view.bellows_squeeze() > 0.5, "the leather compresses during the stroke")
	xf = view.bellows_art_xform()
	check_eq(xf[0] + UiTokens.SMELT_BELLOWS_NOZZLE * float(xf[1]), nozzle_before, "the frame and nozzle stay put")
	check(fx.wind > 0.5, "the pump pushes the fire right")
	check(fx.gust_age < fx.tuning.gust_seconds, "the gust is showing")
	for i in 120:
		fx.step(1.0 / 60.0)
	check(fx.wind < 0.01, "the fire recovers to its normal upward flicker")
	check(fx.gust_age >= fx.tuning.gust_seconds, "the gust is gone")
	_close(game)


func test_used_up_coal_fades_out() -> void:
	var game := _open()
	var fx: SmeltingFx = game._view.fx
	_run_fx(game, 2.0, _hot(game))
	check(fx.coals.size() > 0, "coals tracked")
	game.firebox.pieces.clear()
	fx.step(1.0 / 60.0)
	for c: SmeltingFx.Coal in fx.coals.values():
		check(c.gone and c.presence < 1.0, "a used-up coal starts fading, not vanishing")
	_run_fx(game, 3.0, _hot(game))
	check_eq(fx.coals.size(), 0, "its glow and flames are gone")
	check_eq(fx.count(SmeltingFx.FLAME), 0, "no flames left")
	for s in fx.shared:
		check(s.alpha <= 0.01, "and the shared fire has died down")
	_close(game)


func test_practice_and_real_draw_the_same() -> void:
	var counts := []
	for practice in [true, false]:
		var game := _open(practice)
		_run_fx(game, 2.0, game.band_max)
		counts.append([game._view.fx.count(SmeltingFx.FLAME), game._view.fx.count(SmeltingFx.EMBER)])
		_close(game)
	check_eq(counts[0], counts[1], "the same fire in practice and in a real smelt")


func test_effects_change_nothing_and_block_nothing() -> void:
	var game := _open()
	var view: SmeltingView = game._view
	for c in view.get_children():
		if c is Control:
			check_eq((c as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, "art layers ignore the mouse")
	var probe := view.firebox_rect().get_center()
	var before := [game.temperature, game.fuel, game.ash, game.melt, game.balance, game.firebox.pieces.size(), view.hit(probe), view.hit(view.coal_rect().get_center()), view.hit(view.bellows_rect().get_center())]
	_run_fx(game, 3.0, game.temperature)
	game.pumps += 1  # a pump as the effects see it
	view.fx.step(0.2)
	var after := [game.temperature, game.fuel, game.ash, game.melt, game.balance, game.firebox.pieces.size(), view.hit(probe), view.hit(view.coal_rect().get_center()), view.hit(view.bellows_rect().get_center())]
	check_eq(after, before, "the effects leave heat, fuel, ash, melt, balance and hit targets alone")
	_close(game)


func test_reduced_effects_and_bounded_particles() -> void:
	var game := _open()
	var fx: SmeltingFx = game._view.fx
	fx.plume = false  # the separate flames, still used with reduced effects
	var box := game.firebox
	# The most coal the bed can hold, all burning hard, pumped over and over.
	for i in 60:
		box.add_piece(Vector2(5.0 + (i % 15) * 6.0, box.height - 4.0 - (i / 15) * 5.0), 0.4)
	for i in 600:
		game.temperature = game.band_max + 50.0
		if i % 20 == 0:
			game.pumps += 1
		fx.step(1.0 / 60.0)
	var t := fx.tuning
	var bound := box.pieces.size() * t.flame_max_per_coal + t.ember_cap + t.smoke_cap + 4 * 60
	check(fx.particles.size() <= bound, "particle count stays bounded (%d <= %d)" % [fx.particles.size(), bound])
	check(fx.count(SmeltingFx.EMBER) <= t.ember_cap, "embers capped")
	check(fx.count(SmeltingFx.SMOKE) <= t.smoke_cap, "smoke capped")
	AccessibilitySettings.persist = false
	AccessibilitySettings.set_reduced_effects(true)
	fx.particles.clear()
	game._view.advance_fx(1.0 / 60.0)
	check(fx.reduced, "the view passes reduced effects on")
	for i in 120:
		game.pumps += 1 if i == 60 else 0
		game.temperature = game.band_max
		fx.step(1.0 / 60.0)
	for p in box.pieces:
		check(fx.flames_on(p) <= t.reduced_flame_max_per_coal, "one steady flame per coal")
	check_eq(fx.count(SmeltingFx.EMBER) + fx.count(SmeltingFx.SMOKE), 0, "no embers or smoke")
	check(fx.gust_age > 0.0 and fx.wind > 0.0, "the pump still registers")
	_close(game)


func test_plume_stays_bounded_on_a_packed_bed() -> void:
	var game := _open()
	var fx: SmeltingFx = game._view.fx
	var box := game.firebox
	for i in 60:
		box.add_piece(Vector2(5.0 + (i % 15) * 6.0, box.height - 4.0 - (i / 15) * 5.0), 0.4)
	for i in 600:
		game.temperature = game.band_max + 50.0
		if i % 20 == 0:
			game.pumps += 1
		fx.step(1.0 / 60.0)
	var t := fx.tuning
	var bound := box.pieces.size() * t.plume_max_per_coal + t.ember_cap + t.smoke_cap + 4 * 60
	check(fx.particles.size() <= bound, "particle count stays bounded (%d <= %d)" % [fx.particles.size(), bound])
	_close(game)


func test_fire_plume_is_on_by_default_and_presentation_only() -> void:
	var game := _open()
	var fx: SmeltingFx = game._view.fx
	check(fx.plume, "the plume is on by default")
	fx.plume = false
	_run_fx(game, 1.0, _hot(game))
	check_eq(fx.count(SmeltingFx.PLUME), 0, "the usual flames draw without it")
	_close(game)
	game = _open()
	fx = game._view.fx
	fx.plume = true
	var box := game.firebox
	box.pieces.clear()
	var piece = box.add_piece(Vector2(28, box.height - 8.0), 1.0)
	var before := [game.temperature, game.fuel, game.ash, game.melt, game.balance]
	_run_fx(game, 1.0, _hot(game))
	check(fx.count(SmeltingFx.PLUME) > 0, "a burning coal sends up a plume")
	check_eq(fx.flames_on(piece), 0, "the plume stands in for the separate flames")
	for p in fx.particles:
		if p.kind == SmeltingFx.PLUME:
			check(p.coal == piece, "every puff belongs to its coal")
			check(p.pos.y < piece.pos.y + piece.r, "puffs rise from the coal, not below it")
	# A sideways drag lays puffs along the path, so the trail stays connected behind the coal.
	for i in 20:
		piece.pos.x += 2.0
		game.temperature = _hot(game)
		fx.step(1.0 / 60.0)
	var xs: Array = []
	for p in fx.particles:
		if p.kind == SmeltingFx.PLUME:
			xs.append(p.pos.x)
	xs.sort()
	var gap := 0.0
	for i in range(1, xs.size()):
		gap = maxf(gap, xs[i] - xs[i - 1])
	check(gap < piece.r * 2.0, "no gap wider than a coal in the dragged trail (%.1f)" % gap)
	check(fx.particles.size() <= fx.tuning.plume_max_per_coal + fx.tuning.ember_cap + fx.tuning.smoke_cap + 60, "the plume stays bounded")
	game.temperature = before[0]
	check_eq([game.temperature, game.fuel, game.ash, game.melt, game.balance], before, "the plume leaves heat, fuel, ash, melt and balance alone")
	# Reduced effects keep the old steady flame.
	AccessibilitySettings.persist = false
	AccessibilitySettings.set_reduced_effects(true)
	fx.particles.clear()
	game._view.advance_fx(1.0 / 60.0)
	_run_fx(game, 1.0, _hot(game))
	check_eq(fx.count(SmeltingFx.PLUME), 0, "no plume with reduced effects")
	check(fx.flames_on(piece) >= 1, "one steady flame instead")
	_close(game)


## First and last+1 columns of `img` holding a clearly visible pixel (alpha > 0.1; faint
## antialiasing specks do not count), as a Rect2 spanning those columns.
func _solid_columns(img: Image) -> Rect2:
	var lo := img.get_width()
	var hi := 0
	for y in range(0, img.get_height(), 8):
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.1:
				lo = mini(lo, x)
				hi = maxi(hi, x + 1)
	return Rect2(lo, 0, hi - lo, img.get_height())


func test_props_layout() -> void:
	var game := _open()
	var view: SmeltingView = game._view
	check(view.props(), "props drawn over the painted furnace")
	var chamber := view.chamber_rect()
	var xf := view.crucible_xform(chamber)
	var crucible := Rect2(xf[0], UiTokens.SMELT_CRUCIBLE_CANVAS * float(xf[1]))
	check(chamber.grow(1.0).encloses(crucible), "the crucible sits in the upper chamber")
	game.melt = 0.0
	var empty := view.crucible_liquid_rect()
	game.melt = 1.0
	var full := view.crucible_liquid_rect()
	check(full.position.y < empty.position.y, "the pool rises as the charge melts")
	# One pot (R3 cauldron): the rear wall's back rim rises above the front's horn tips, the rear
	# stays within the front's width, and it still sits inside the chamber.
	var k: float = xf[1]
	var rear := view.crucible_rear_rect(xf[0], k)
	check(rear.position.y < crucible.position.y, "the back rim rises above the front's rim")
	# The painted part of each piece (their canvases have transparent margins).
	var rear_img := UiTheme.tex(UiTokens.SMELT_CRUCIBLE_REAR).get_image()
	var front_img := UiTheme.tex(UiTokens.SMELT_CRUCIBLE_FRONT).get_image()
	var ru := _solid_columns(rear_img)
	var fu := _solid_columns(front_img)
	var sx := rear.size.x / rear_img.get_width()
	var rear_l := rear.position.x + ru.position.x * sx
	var rear_r := rear.position.x + ru.end.x * sx
	check(rear_l >= crucible.position.x + fu.position.x * k - 1.0 and rear_r <= crucible.position.x + fu.end.x * k + 1.0, "the rear wall stays inside the front's width")
	check(rear.end.y < crucible.end.y, "the rear wall ends behind the front's body")
	check(chamber.grow(1.0).encloses(rear), "the rear wall stays in the chamber")
	check(UiTheme.tex(UiTokens.SMELT_CRUCIBLE_FRONT_JOINED) != null, "the joined front is imported")
	check(view.art_rect().end.x < view.thermo_rect().position.x - 20.0, "the gauge frame clears the furnace")
	check(view.thermo_rect().end.x + 100.0 < view.panel_rect().position.x, "and the panel")
	_close(game)
