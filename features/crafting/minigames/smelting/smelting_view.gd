class_name SmeltingView
extends Control
## Placeholder art for the smelting minigame, drawn with shapes: bellows, furnace with fire and
## crucible, draught needle on the chimney, coal pile, ash door with the swinging shovel, a big
## thermometer with the band and ideal zone, and the gauges. Reads everything from `game`; changes
## nothing. Layout is relative to `size` (the stage is at least 1280 x 620).

const BRICK := Color("6b3a2a")
const BRICK_DARK := Color("3d2119")
const SOOT := Color("1c1412")
const TEXT := Color("ece6dc")
const TEXT_DIM := Color("a89f92")
const BAND := Color("c9a04a")
const COLD := Color("4a5a78")
const HOT := Color("d64541")
const MELT := Color("f08a24")
const HOVER := Color(1.0, 0.95, 0.7, 0.9)

var game: SmeltingMinigame
## &"coal", &"ash", &"bellows" or &"" under the mouse (set by the minigame).
var hover: StringName = &"":
	set(value):
		if value != hover:
			hover = value
			queue_redraw()


# --- Layout ------------------------------------------------------------------------------------

func _r(x0: float, y0: float, x1: float, y1: float) -> Rect2:
	return Rect2(size.x * x0, size.y * y0, size.x * (x1 - x0), size.y * (y1 - y0))


func bellows_rect() -> Rect2: return _r(0.06, 0.34, 0.21, 0.64)
func coal_rect() -> Rect2: return _r(0.05, 0.70, 0.22, 0.93)
func furnace_rect() -> Rect2: return _r(0.27, 0.14, 0.53, 0.80)
func firebox_rect() -> Rect2: return _r(0.30, 0.40, 0.50, 0.70)
func ash_rect() -> Rect2: return _r(0.32, 0.80, 0.48, 0.92)
func chimney_rect() -> Rect2: return _r(0.37, 0.02, 0.43, 0.14)
func thermo_rect() -> Rect2: return _r(0.60, 0.05, 0.635, 0.88)
func panel_rect() -> Rect2: return _r(0.70, 0.04, 0.985, 0.96)


## What is under a point: &"coal", &"ash", &"bellows" or &"".
func hit(p: Vector2) -> StringName:
	if coal_rect().has_point(p):
		return &"coal"
	if ash_rect().grow(6).has_point(p):
		return &"ash"
	if bellows_rect().has_point(p):
		return &"bellows"
	return &""


## Top of the thermometer scale.
func display_max() -> float:
	return minf(game.furnace_max, game.band_max + game.cfg.display_headroom_degrees)


func temp_to_y(t: float) -> float:
	var r := thermo_rect()
	var k := inverse_lerp(game.cfg.display_min_temperature, display_max(), t)
	return lerpf(r.end.y, r.position.y, clampf(k, 0.0, 1.0))


static func fire_colour(t: float) -> Color:
	if t < 1000.0:
		return Color("5a1a10").lerp(Color("b8361a"), clampf(inverse_lerp(700.0, 1000.0, t), 0.0, 1.0))
	if t < 1300.0:
		return Color("b8361a").lerp(Color("f08a24"), inverse_lerp(1000.0, 1300.0, t))
	if t < 1450.0:
		return Color("f08a24").lerp(Color("ffd84a"), inverse_lerp(1300.0, 1450.0, t))
	return Color("ffd84a").lerp(Color("fff6e0"), clampf(inverse_lerp(1450.0, 1700.0, t), 0.0, 1.0))


# --- Drawing -----------------------------------------------------------------------------------

func _draw() -> void:
	if game == null or game.cfg == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("161114"))
	_draw_title()
	_draw_bellows()
	_draw_furnace()
	_draw_ash_door()
	_draw_coal()
	_draw_thermometer()
	_draw_panel()


func _font() -> Font:
	return ThemeDB.fallback_font


func _text(pos: Vector2, s: String, font_size: int = 15, colour: Color = TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(_font(), pos, s, align, width, font_size, colour)


func _draw_title() -> void:
	var ctx := game.context
	var name := ctx.recipe.display_name if ctx.recipe else "Smelting"
	_text(Vector2(size.x * 0.02, 26), "Smelting: %s" % name, 20)
	var kit := PackedStringArray()
	for role: StringName in [&"bellows", &"furnace", &"shovel"]:
		kit.append(ctx.implement(role).describe())
	_text(Vector2(size.x * 0.02, 46), "  ".join(kit), 13, TEXT_DIM)


func _draw_bellows() -> void:
	var r := bellows_rect()
	# Compression follows the stroke: 0 at rest, 1 halfway, back to 0.
	var squeeze := 0.0
	if game.stroke_left > 0.0:
		var k := 1.0 - game.stroke_left / game.cfg.pump_stroke_seconds
		squeeze = sin(k * PI)
	var nozzle := Vector2(r.end.x, r.get_center().y)
	var back_top := Vector2(r.position.x, r.position.y + r.size.y * (0.05 + 0.33 * squeeze))
	var back_bot := Vector2(r.position.x, r.end.y - r.size.y * (0.05 + 0.33 * squeeze))
	var leather := PackedVector2Array([back_top, nozzle + Vector2(-r.size.x * 0.12, -r.size.y * 0.08), nozzle + Vector2(-r.size.x * 0.12, r.size.y * 0.08), back_bot])
	draw_colored_polygon(leather, Color("7a5230"))
	draw_polyline(leather + PackedVector2Array([back_top]), Color("4a3018"), 3.0)
	draw_line(back_top, nozzle + Vector2(-r.size.x * 0.12, -r.size.y * 0.08), Color("a07040"), 6.0)
	draw_line(back_bot, nozzle + Vector2(-r.size.x * 0.12, r.size.y * 0.08), Color("a07040"), 6.0)
	draw_line(back_top + Vector2(-r.size.x * 0.05, 0), back_top, Color("a07040"), 5.0)
	# Pipe into the furnace.
	var f := furnace_rect()
	draw_line(nozzle + Vector2(-r.size.x * 0.12, 0), Vector2(f.position.x, nozzle.y), Color("555055"), 10.0)
	if game.stroke_left > 0.0:
		for i in 3:
			var x := lerpf(nozzle.x, f.position.x, fposmod(game.elapsed() * 4.0 + i / 3.0, 1.0))
			draw_circle(Vector2(x, nozzle.y), 3.0, Color(1, 1, 1, 0.5 * squeeze))
	if hover == &"bellows":
		draw_rect(r, HOVER, false, 2.0)
	_text(Vector2(r.position.x, r.position.y - 10), "SPACE: pump", 16, TEXT)
	_text(Vector2(r.position.x, r.end.y + 20), "Each pump: +%d degrees" % roundi(game.next_pump_heat()), 13, TEXT_DIM)


func _draw_furnace() -> void:
	var f := furnace_rect()
	var c := chimney_rect()
	draw_rect(c, BRICK_DARK)
	draw_rect(f, BRICK)
	# Bricks.
	var rows := 12
	for i in rows:
		var y := f.position.y + f.size.y * i / rows
		draw_line(Vector2(f.position.x, y), Vector2(f.end.x, y), BRICK_DARK, 1.0)
		var off := 0.5 if i % 2 == 0 else 0.0
		for j in 6:
			var x := f.position.x + f.size.x * (j + off) / 6.0
			if x > f.position.x and x < f.end.x:
				draw_line(Vector2(x, y), Vector2(x, y + f.size.y / rows), BRICK_DARK, 1.0)
	_draw_draught_dial()

	# Firebox: glow by temperature, flames that lean with the draught.
	var fb := firebox_rect()
	draw_rect(fb, SOOT)
	var t := game.temperature
	var glow := fire_colour(t)
	var strength := game.fire_strength()
	draw_rect(fb.grow(-4), glow.darkened(0.65 - 0.35 * strength))
	var bed_h := fb.size.y * 0.18 * clampf(game.fuel / game.cfg.fuel_bed_max_lumps, 0.0, 1.0) + 4.0
	var bed := Rect2(fb.position.x + 6, fb.end.y - bed_h - 4, fb.size.x - 12, bed_h)
	draw_rect(bed, Color("2a2420"))
	for i in int(game.fuel * 4.0):
		var px := bed.position.x + fposmod(i * 37.0, bed.size.x - 10.0) + 5.0
		var py := bed.end.y - fposmod(i * 13.0, maxf(bed.size.y - 6.0, 1.0)) - 4.0
		draw_circle(Vector2(px, py), 5.0, glow.darkened(0.3))
	var lean := 0.0
	if game.draught_amplitude > 0.0:
		lean = clampf(game.draught_push / 10.0, -1.0, 1.0)
	var n := 7
	for i in n:
		var x := fb.position.x + fb.size.x * (i + 0.5) / n
		var flick := 0.75 + 0.25 * sin(game.elapsed() * 9.0 + i * 1.9)
		var h := fb.size.y * 0.55 * strength * flick * clampf(inverse_lerp(700.0, 1450.0, t), 0.25, 1.0)
		var base_y := bed.position.y
		var tip := Vector2(x + lean * 14.0, base_y - h)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 11, base_y), tip, Vector2(x + 11, base_y)]), glow)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 5, base_y), Vector2(x + lean * 8.0, base_y - h * 0.55), Vector2(x + 5, base_y)]), glow.lightened(0.4))
	# Crucible with the charge melting.
	var cx := fb.get_center().x
	var top := fb.position.y + fb.size.y * 0.18
	var bot := fb.position.y + fb.size.y * 0.62
	var w_top := fb.size.x * 0.34
	var w_bot := fb.size.x * 0.24
	var body := PackedVector2Array([Vector2(cx - w_top / 2, top), Vector2(cx + w_top / 2, top), Vector2(cx + w_bot / 2, bot), Vector2(cx - w_bot / 2, bot)])
	draw_colored_polygon(body, Color("5c5048"))
	var melt := game.melt
	var liquid_top := lerpf(bot - 4, top + 6, 0.25 + 0.6 * melt)
	var k := inverse_lerp(top, bot, liquid_top)
	var half_w := lerpf(w_top, w_bot, k) / 2 - 4
	draw_colored_polygon(PackedVector2Array([Vector2(cx - half_w, liquid_top), Vector2(cx + half_w, liquid_top), Vector2(cx + w_bot / 2 - 4, bot - 4), Vector2(cx - w_bot / 2 + 4, bot - 4)]), Color("6a6a70").lerp(Color("ffb347"), melt))
	# Unmelted lumps sit on top until the charge is mostly liquid.
	for i in 4:
		var a := clampf(1.0 - melt * 1.4 + i * 0.05, 0.0, 1.0)
		if a > 0.02:
			draw_circle(Vector2(cx - half_w * 0.6 + i * half_w * 0.4, liquid_top - 4), 7.0 * a + 2.0, Color("7d7672").lerp(glow, melt))
	draw_polyline(body + PackedVector2Array([body[0]]), Color("2d2622"), 3.0)

	# Message under the firebox.
	if game.message_left > 0.0:
		_text(Vector2(f.position.x - 40, f.end.y - 8), game.message, 14, Color("ffcf8a"), HORIZONTAL_ALIGNMENT_CENTER, f.size.x + 80)


## The draught: a needle on the chimney showing which way it is pushing the heat right now.
func _draw_draught_dial() -> void:
	var c := chimney_rect()
	var centre := Vector2(c.end.x + size.x * 0.05, c.get_center().y + 4)
	var rad := minf(size.y * 0.055, 34.0)
	draw_circle(centre, rad, Color("2a2328"))
	draw_arc(centre, rad, 0, TAU, 32, Color("8a8078"), 2.0)
	_text(centre + Vector2(-rad, -rad - 6), "Draught", 13, TEXT_DIM)
	if game.draught_amplitude <= 0.0:
		_text(centre + Vector2(-rad, 5), "steady", 12, TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, rad * 2)
		return
	# Needle angle follows the draught's push: up = heating, down = cooling.
	var push := clampf(game.draught_push / maxf(game.draught_amplitude * TAU / game.cfg.draught_period_seconds, 0.001), -1.0, 1.0)
	var tip := centre + Vector2(sin(push * 1.2), -cos(push * 1.2)) * rad * 0.85
	var colour := HOT if push > 0.0 else Color("7fb0ff")
	draw_line(centre, tip, colour, 3.0)
	draw_circle(centre, 3.0, TEXT)
	_text(centre + Vector2(-rad - 10, rad + 15), "pushing %s" % ("up" if push > 0.0 else "down"), 12, colour, HORIZONTAL_ALIGNMENT_CENTER, rad * 2 + 20)


func _draw_ash_door() -> void:
	var r := ash_rect()
	draw_rect(r, SOOT)
	var fill := clampf(game.ash / game.cfg.ash_max, 0.0, 1.0)
	var ash_h := r.size.y * 0.85 * fill
	draw_rect(Rect2(r.position.x + 3, r.end.y - ash_h - 3, r.size.x - 6, ash_h), Color("8c8784"))
	draw_rect(r, Color("2d2622"), false, 3.0)
	# Centre mark and the swinging shovel (still for the grade S shovel).
	var cx := r.get_center().x
	draw_line(Vector2(cx, r.position.y - 6), Vector2(cx, r.position.y + 6), Color("e8b923"), 3.0)
	var sx := cx + game.shovel_offset() * (r.size.x * 0.5 - 6.0)
	var ready := game.scoop_left <= 0.0
	var blade := Rect2(sx - 10, r.position.y - 30, 20, 16)
	draw_line(Vector2(sx, r.position.y - 60), Vector2(sx, blade.position.y), Color("8a6a40"), 4.0)
	draw_rect(blade, Color("b0b4b8") if ready else Color("6a6e72"))
	if hover == &"ash":
		draw_rect(r.grow(4), HOVER, false, 2.0)
	_text(Vector2(r.position.x - 30, r.end.y + 16), "Click: shovel ash", 14, TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 60)


func _draw_coal() -> void:
	var r := coal_rect()
	var count := game.consumable_count(&"coal")
	var pile := mini(count, 14)
	for i in pile:
		var row := 0
		var idx := i
		var per := 5
		while idx >= per and per > 1:
			idx -= per
			per -= 1
			row += 1
		var x := r.position.x + r.size.x * 0.15 + (idx + row * 0.5) * r.size.x * 0.15
		var y := r.end.y - 26 - row * 14
		draw_circle(Vector2(x, y), 11.0, Color("1e1c1e"))
		draw_circle(Vector2(x - 3, y - 3), 4.0, Color("3a383c"))
	if hover == &"coal":
		draw_rect(r, HOVER, false, 2.0)
	var label := "Click: add coal (practice)" if game.context.practice else "Click: add coal (%d left)" % count
	_text(Vector2(r.position.x, r.position.y + 2), label, 14, TEXT)


func _draw_thermometer() -> void:
	var r := thermo_rect()
	draw_rect(r.grow(3), Color("2a2328"))
	# Coloured zones: cold, band, ideal (gold), too hot.
	var y_min := temp_to_y(game.band_min)
	var y_max := temp_to_y(game.band_max)
	var y_i0 := temp_to_y(game.ideal - game.ideal_half)
	var y_i1 := temp_to_y(game.ideal + game.ideal_half)
	draw_rect(Rect2(r.position.x, y_min, r.size.x, r.end.y - y_min), COLD)
	draw_rect(Rect2(r.position.x, y_max, r.size.x, y_min - y_max), BAND.darkened(0.25))
	draw_rect(Rect2(r.position.x, y_i1, r.size.x, y_i0 - y_i1), Color("e8b923"))
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, y_max - r.position.y), HOT.darkened(0.3))
	for t in [game.band_min, game.ideal, game.band_max, display_max()]:
		var y := temp_to_y(t)
		draw_line(Vector2(r.position.x - 6, y), Vector2(r.position.x, y), TEXT_DIM, 1.0)
		_text(Vector2(r.position.x - 56, y + 5), str(roundi(t)), 12, TEXT_DIM)
	_text(Vector2(r.end.x + 40, (y_i0 + y_i1) * 0.5 + 5), "ideal", 12, Color("e8b923"))
	_text(Vector2(r.end.x + 40, y_max - 4), "burns", 12, HOT)
	# Hollow marker: where the heat already on its way (and the draught) will take the furnace.
	# Worse bellows deliver their heat later, so this runs further ahead of the real marker.
	var ahead := game.forecast(game.heat_arrival)
	var y_ahead := temp_to_y(ahead)
	var ahead_pts := PackedVector2Array([Vector2(r.position.x - 2, y_ahead), Vector2(r.position.x - 16, y_ahead - 8), Vector2(r.position.x - 16, y_ahead + 8), Vector2(r.position.x - 2, y_ahead)])
	draw_polyline(ahead_pts, Color(1, 1, 1, 0.8), 2.0)
	# Current temperature marker.
	var y := temp_to_y(game.temperature)
	var colour := TEXT
	if game.temperature > game.band_max:
		colour = HOT
	elif game.in_ideal():
		colour = Color("ffe680")
	draw_colored_polygon(PackedVector2Array([Vector2(r.end.x + 2, y), Vector2(r.end.x + 16, y - 8), Vector2(r.end.x + 16, y + 8)]), colour)
	draw_line(Vector2(r.position.x - 4, y), Vector2(r.end.x + 2, y), colour, 3.0)
	_text(Vector2(r.position.x - 30, r.end.y + 22), "%d°" % roundi(game.temperature), 18, colour, HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 60)
	# Draught arrow beside the marker: which way, and how hard, it is pushing.
	if game.draught_amplitude > 0.0:
		var push := game.draught_push
		var len := clampf(push * 2.0, -40.0, 40.0)
		if absf(len) > 2.0:
			var ax := r.end.x + 26
			var arrow_colour := HOT if push > 0.0 else Color("7fb0ff")
			draw_line(Vector2(ax, y), Vector2(ax, y - len), arrow_colour, 3.0)
			var head := y - len
			var dir := -signf(len)
			draw_colored_polygon(PackedVector2Array([Vector2(ax - 6, head), Vector2(ax + 6, head), Vector2(ax, head + dir * 8.0)]), arrow_colour)


func _bar(pos: Vector2, w: float, label: String, value: float, colour: Color, right_text: String, flash := false) -> float:
	_text(pos + Vector2(0, 14), label, 14, TEXT)
	var bar := Rect2(pos + Vector2(0, 20), Vector2(w, 14))
	draw_rect(bar, Color("2a2328"))
	var c := colour
	if flash and fposmod(game.elapsed(), 0.5) < 0.25:
		c = c.lightened(0.5)
	draw_rect(Rect2(bar.position, Vector2(w * clampf(value, 0.0, 1.0), bar.size.y)), c)
	_text(Vector2(pos.x, pos.y + 14), right_text, 13, TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, w)
	return 44.0


func _draw_panel() -> void:
	var p := panel_rect()
	draw_rect(p, Color(0.1, 0.09, 0.11, 0.9))
	var x := p.position.x + 14
	var w := p.size.x - 28
	var y := p.position.y + 10
	var cfg := game.cfg
	y += _bar(Vector2(x, y), w, "Melt", game.melt, MELT, "%d%%" % roundi(game.melt * 100.0))
	y += _bar(Vector2(x, y), w, "Burn meter", game.burn_seconds / cfg.burn_seconds_to_fail, HOT,
			"%.1f / %d s above %d°" % [game.burn_seconds, roundi(cfg.burn_seconds_to_fail), roundi(game.band_max)], game.temperature > game.band_max)
	y += _bar(Vector2(x, y), w, "Fuel in the bed", game.fuel / cfg.fuel_bed_max_lumps, Color("c86a2a"),
			"%.1f lumps" % game.fuel, game.fuel < cfg.fuel_low_warning_lumps)
	y += _bar(Vector2(x, y), w, "Ash", game.ash / cfg.ash_max, Color("8c8784"),
			"pumps at %d%%" % roundi(game.airflow() * 100.0), game.ash >= cfg.ash_max * 0.6)
	var st := game.context.stamina
	if st != null:
		var cap := maxf(st.capacity(), 0.001)
		y += _bar(Vector2(x, y), w, "Working stamina", st.current / cap, Color("5aa0e0"),
				"free (practice)" if game.context.practice else "%d / %d" % [roundi(st.current), roundi(cap)])
	y += 8
	var par := game.context.par_seconds
	_text(Vector2(x, y + 14), "Time %.1f s  (par %d s)" % [game.elapsed(), roundi(par)], 15, TEXT)
	y += 22
	_text(Vector2(x, y + 14), "Speed so far: %d%%" % roundi(game.speed_score_now() * 100.0), 14, TEXT_DIM)
	y += 20
	var prec := game.precision_now() if game.reached_band else 0.0
	_text(Vector2(x, y + 14), "Heat control so far: %s" % ("%d%%" % roundi(prec * 100.0) if game.reached_band else "starts at %d°" % roundi(game.band_min)), 14, TEXT_DIM)
	y += 20
	if game.reached_band:
		var share := 100.0 * game.ideal_seconds / maxf(game.measured_seconds, 0.001)
		_text(Vector2(x, y + 14), "In the ideal zone: %d%%" % roundi(share), 14, TEXT_DIM)
	y += 28
	var tips := [
		"Keep the marker in the gold zone.",
		"Hollow marker: where the heat on its way will take it.",
		"Add coal before the fuel runs out.",
		"Clear ash when pumps get weak.",
	]
	for tip in tips:
		_text(Vector2(x, y + 14), tip, 13, TEXT_DIM)
		y += 18
	if not game.running and game.result != null:
		y += 10
		var text := "Melt complete." if not game.result.failed else game.result.fail_text
		_text(Vector2(x, y + 16), text, 16, Color("ffcf8a") if game.result.failed else Color("ffe680"), HORIZONTAL_ALIGNMENT_LEFT, w)
