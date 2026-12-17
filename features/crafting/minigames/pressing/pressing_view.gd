class_name PressingView
extends Control
## Placeholder art for the powder pressing minigame, drawn with shapes: the ore bin, the press
## (frame, screw and punch) over the die, the lumps and powder in the die, the hammer and its
## charge meter, the brush, and the panel with the readouts and buttons. Replaceable: nothing
## here affects play, and every rect is worked out from `size`.

const TEXT := Color("ece6dc")
const TEXT_DIM := Color("a89f92")
const GOLD := Color("e8b923")
const HOT := Color("d64541")
const COLD := Color("5a8ad6")
const WOOD := Color("6b4a2e")
const WOOD_DARK := Color("3e2a1a")
const IRON := Color("4a4c54")
const IRON_LIGHT := Color("7a7e8a")
const ORE := Color("6e7584")
const ORE_DARK := Color("3a3f4a")
const POWDER := Color("8a8f9c")
const POWDER_PRESSED := Color("a6acb8")
const HOVER := Color(1.0, 0.95, 0.7, 0.9)

var game: PressingMinigame
## &"bin", &"die", &"press", &"take_out", &"put_down" or &"" under the mouse (set by the minigame).
var hover: StringName = &"":
	set(value):
		if value != hover:
			hover = value
			queue_redraw()
var pointer := Vector2(-1000, -1000)

var _flash_point := Vector2.ZERO
var _flash_hit := false
var _flash_at := -10.0


# --- Layout ------------------------------------------------------------------------------------

func _r(x0: float, y0: float, x1: float, y1: float) -> Rect2:
	return Rect2(size.x * x0, size.y * y0, size.x * (x1 - x0), size.y * (y1 - y0))


func bin_rect() -> Rect2: return _r(0.03, 0.58, 0.17, 0.95)
func press_area() -> Rect2: return _r(0.20, 0.07, 0.67, 0.97)
func panel_rect() -> Rect2: return _r(0.70, 0.03, 0.985, 0.97)


func _button(i: int) -> Rect2:
	var p := panel_rect()
	var h := 38.0
	return Rect2(p.position.x + 14, p.end.y - 14 - (3 - i) * (h + 8), p.size.x - 28, h)


func press_button_rect() -> Rect2: return _button(0)
func take_out_rect() -> Rect2: return _button(1)
func put_down_rect() -> Rect2: return _button(2)


## The die on screen: as wide as the press allows, keeping the tray's proportions.
func die_rect() -> Rect2:
	var a := press_area()
	var w := a.size.x - 90.0
	var h := w * game.tray.height / game.tray.width
	h = minf(h, a.size.y * 0.62)
	w = h * game.tray.width / game.tray.height
	return Rect2(a.get_center().x - w * 0.5, a.end.y - 24.0 - h, w, h)


func tray_scale() -> float:
	return die_rect().size.x / game.tray.width


func to_tray(p: Vector2) -> Vector2:
	return (p - die_rect().position) / tray_scale()


func to_screen(b: Vector2) -> Vector2:
	return die_rect().position + b * tray_scale()


func hit(p: Vector2) -> StringName:
	if bin_rect().has_point(p):
		return &"bin"
	var d := die_rect()
	if Rect2(d.position.x, d.position.y - 50.0, d.size.x, d.size.y + 50.0).has_point(p):
		return &"die"
	if press_button_rect().has_point(p):
		return &"press"
	if take_out_rect().has_point(p):
		return &"take_out"
	if put_down_rect().has_point(p):
		return &"put_down"
	return &""


func flash_strike(point: Vector2, landed: bool) -> void:
	_flash_point = point
	_flash_hit = landed
	_flash_at = game.elapsed()


# --- Drawing -----------------------------------------------------------------------------------

func _draw() -> void:
	if game == null or game.tray == null:
		return
	MinigameArt.draw_backdrop(self, Rect2(Vector2.ZERO, size), Color("15121a"))
	_draw_title()
	_draw_bench()
	_draw_bin()
	_draw_die()
	_draw_press()
	_draw_brush()
	_draw_hammer()
	_draw_hand()
	_draw_panel()


func _font() -> Font:
	return MinigameArt.font()


func _text(pos: Vector2, s: String, font_size: int = 15, colour: Color = TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(_font(), pos, s, align, width, font_size, colour)


func _draw_title() -> void:
	var ctx := game.context
	var name := ctx.recipe.display_name if ctx.recipe else "Pressing"
	_text(Vector2(size.x * 0.02, 26), "Crush and press: %s" % name, 20)
	var kit: Array[String] = []
	for role: StringName in [&"workbench", &"hammer", &"brush"]:
		if ctx.implements.has(role):
			kit.append(ctx.implement(role).describe())
	_text(Vector2(size.x * 0.02, 46), "  ".join(kit), 13, TEXT_DIM)


func _draw_bench() -> void:
	var a := press_area()
	var top := a.end.y - 22.0
	draw_rect(Rect2(size.x * 0.02, top, a.end.x - size.x * 0.02 + 10.0, 18.0), WOOD)
	draw_rect(Rect2(size.x * 0.02, top + 18.0, a.end.x - size.x * 0.02 + 10.0, 4.0), WOOD_DARK)


func _draw_bin() -> void:
	var r := bin_rect()
	var body := Rect2(r.position.x, r.position.y + 30.0, r.size.x, r.size.y - 30.0)
	draw_rect(body, WOOD_DARK)
	draw_rect(body.grow(-5.0), Color("2a1d13"))
	if hover == &"bin":
		draw_rect(body, HOVER, false, 2.0)
	# The lumps still in the bin, in a heap.
	var n := game.bin.size()
	var k := tray_scale()
	for i in n:
		var size_ore: float = game.bin[i]
		var rr := SmeltingFirebox.radius_for(size_ore, game.cfg.tray.coal_radius_per_lump) * k * 0.8
		var col := i % 4
		var row := i / 4
		var c := Vector2(body.position.x + 16.0 + col * (body.size.x - 32.0) / 3.0, body.end.y - 14.0 - row * 22.0)
		_lump(c, rr, 0.13 * i + 0.3, ORE, 0.0)
	var label := "Ore bin: %d lumps" % n if n > 0 else "Ore bin: empty"
	_text(Vector2(r.position.x, r.position.y + 20.0), label, 14, TEXT if n > 0 else TEXT_DIM)
	if n > 0 and game.in_hand <= 0.0:
		_text(Vector2(r.position.x, r.position.y + 2.0), "Click to pick up", 12, TEXT_DIM)


func _draw_die() -> void:
	var d := die_rect()
	var tray := game.tray
	var k := tray_scale()
	# Mould walls and floor.
	draw_rect(Rect2(d.position.x - 10.0, d.position.y, 10.0, d.size.y + 10.0), IRON)
	draw_rect(Rect2(d.end.x, d.position.y, 10.0, d.size.y + 10.0), IRON)
	draw_rect(Rect2(d.position.x - 10.0, d.end.y, d.size.x + 20.0, 10.0), IRON)
	draw_rect(d, Color("1d1b22"))
	if hover == &"die":
		draw_rect(d.grow(2.0), Color(HOVER, 0.35), false, 1.0)
	# The average level, scribed on the die wall.
	var mean := tray.mean_grains()
	if mean > 0.0:
		var my := to_screen(Vector2(0, tray.height - mean * tray.cfg.grain_height)).y
		var x := d.position.x
		while x < d.end.x:
			draw_line(Vector2(x, my), Vector2(minf(x + 6.0, d.end.x), my), Color(GOLD, 0.45), 1.0)
			x += 11.0
		_text(Vector2(d.position.x + 10.0, my - 9.0), "average level", 11, Color(GOLD, 0.8))
	# Powder columns. After a fresh press, coloured by how far each is off the average.
	var fresh := game.press_fresh and not game.last_press.is_empty()
	var dev: PackedFloat32Array = game.last_press.get("deviations", PackedFloat32Array())
	var tol := game.cfg.even_tolerance_grains
	var cw := tray.column_width() * k
	var gh := tray.cfg.grain_height * k
	for i in tray.columns.size():
		var n: int = tray.columns[i].size()
		if n == 0:
			continue
		var x0 := d.position.x + i * cw
		var r := Rect2(x0, d.end.y - n * gh, cw + 0.5, n * gh)
		var col := POWDER_PRESSED if fresh else POWDER
		draw_rect(r, col)
		# A little grain texture so it reads as powder.
		for j in range(0, n, 2):
			draw_rect(Rect2(x0 + ((i * 7 + j * 3) % 5) * cw * 0.15, d.end.y - (j + 1) * gh, 1.5, 1.5), Color(0.25, 0.26, 0.3, 0.6))
		if fresh and i < dev.size():
			var off := dev[i]
			if absf(off) > tol:
				var a := clampf((absf(off) - tol) / maxf(mean * 0.3, 1.0), 0.15, 0.85)
				draw_rect(r, Color(HOT if off > 0.0 else COLD, a))
	if fresh:
		# Low columns: show the gap up to the level in blue.
		for i in mini(dev.size(), tray.columns.size()):
			if dev[i] < -tol:
				var n: int = tray.columns[i].size()
				var x0 := d.position.x + i * cw
				draw_rect(Rect2(x0, d.end.y - mean * gh, cw, (mean - n) * gh), Color(COLD, 0.3))
	for g in tray.falling:
		draw_circle(to_screen(g.pos), maxf(gh * 0.45, 1.2), POWDER)
	# Lumps.
	for p in tray.pieces:
		var c := to_screen(p.pos)
		_lump(c, p.r * k, p.look, ORE, tray.crack_of(p))
		if fresh:
			draw_arc(c, p.r * k + 3.0, 0.0, TAU, 20, HOT, 2.0)
	# Strike flash.
	var since := game.elapsed() - _flash_at
	if since >= 0.0 and since < 0.25:
		var a := 1.0 - since / 0.25
		var fc := to_screen(_flash_point)
		draw_arc(fc, (game.cfg.strike_radius * k) * (1.0 + since * 3.0), 0.0, TAU, 24, Color(1.0, 0.9, 0.6, a) if _flash_hit else Color(0.7, 0.7, 0.7, a * 0.6), 2.0)
	if game.message_left > 0.0:
		_text(Vector2(d.position.x - 40.0, press_area().position.y + 60.0), game.message, 15, Color("ffcf8a"), HORIZONTAL_ALIGNMENT_CENTER, d.size.x + 80.0)


## An ore lump: an irregular polygon, with crack lines as it takes strikes.
func _lump(c: Vector2, r: float, look: float, colour: Color, crack: float) -> void:
	var pts := PackedVector2Array()
	var n := 7
	for i in n:
		var a := TAU * i / n + look * 3.0
		var rr := r * (0.82 + 0.18 * sin(look * 17.0 + i * 2.3))
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, colour.lerp(ORE_DARK, 0.25 * sin(look * 5.0) + 0.25))
	draw_polyline(pts + PackedVector2Array([pts[0]]), ORE_DARK, 1.5)
	draw_line(c + Vector2(-r * 0.4, -r * 0.3), c + Vector2(-r * 0.1, -r * 0.45), Color(1, 1, 1, 0.25), 1.5)
	if crack > 0.05:
		var len := r * clampf(crack, 0.0, 1.0)
		draw_line(c, c + Vector2(cos(look * 9.0), sin(look * 9.0)) * len, Color("1a1c22"), 1.5)
		if crack > 0.4:
			draw_line(c, c + Vector2(cos(look * 9.0 + 2.2), sin(look * 9.0 + 2.2)) * len * 0.8, Color("1a1c22"), 1.5)


func _draw_press() -> void:
	var a := press_area()
	var d := die_rect()
	var k := tray_scale()
	var post_w := 16.0
	var beam_y := a.position.y + 20.0
	draw_rect(Rect2(d.position.x - 40.0, beam_y, post_w, d.end.y - beam_y + 10.0), IRON)
	draw_rect(Rect2(d.end.x + 24.0, beam_y, post_w, d.end.y - beam_y + 10.0), IRON)
	draw_rect(Rect2(d.position.x - 48.0, beam_y - 18.0, d.size.x + 96.0, 22.0), IRON_LIGHT)
	# Where the punch face is: parked above the die, down at the reading, then back up.
	var rest_y := d.position.y - 46.0
	var face_y := rest_y
	if game.pressing():
		var down := game.cfg.compress_down_share
		var stop := d.position.y + game.press_stop_y * k if game.presses > 0 else d.end.y
		var t := game.press_t
		var target := stop if t >= down else d.position.y + game.tray.top_between(0.0, game.tray.width) * k
		if t < down:
			face_y = lerpf(rest_y, target, ease(t / down, 2.0))
		elif t < down + 0.15:
			face_y = stop
		else:
			face_y = lerpf(stop, rest_y, clampf((t - down - 0.15) / maxf(1.0 - down - 0.15, 0.01), 0.0, 1.0))
	draw_rect(Rect2(d.get_center().x - 7.0, beam_y, 14.0, face_y - beam_y - 12.0), Color("8a8270"))
	for i in range(int(beam_y) + 6, int(face_y) - 14, 8):
		draw_line(Vector2(d.get_center().x - 7.0, i), Vector2(d.get_center().x + 7.0, i + 4), Color("5a5446"), 1.0)
	draw_rect(Rect2(d.position.x + 2.0, face_y - 12.0, d.size.x - 4.0, 12.0), IRON_LIGHT)
	draw_rect(Rect2(d.position.x + 2.0, face_y - 2.0, d.size.x - 4.0, 2.0), Color("c8ccd6"))
	draw_rect(Rect2(d.get_center().x - 60.0, beam_y - 32.0, 120.0, 8.0), WOOD)
	if hover == &"press" or game.pressing():
		_text(Vector2(d.position.x, beam_y - 40.0), "SPACE: press", 14, GOLD, HORIZONTAL_ALIGNMENT_CENTER, d.size.x)
	else:
		_text(Vector2(d.position.x, beam_y - 40.0), "SPACE: press", 14, TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, d.size.x)


func _draw_brush() -> void:
	if not game.brushing:
		return
	var head := game.brush_head()
	var r := Rect2(to_screen(head.position), head.size * tray_scale())
	var down := game.brush_down()
	draw_rect(r, Color("c9a26a") if down else Color("c9a26a", 0.6))
	for i in 7:
		var x := r.position.x + (i + 0.5) * r.size.x / 7.0
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y + 3.0), Color("8a6a3a"), 1.0)
	var top := Vector2(r.get_center().x, r.position.y)
	draw_line(top, top + Vector2(-game.brush_facing * 26.0, -44.0), WOOD, 5.0)
	var ax := r.get_center().x
	var ay := r.position.y - 10.0
	var f := game.brush_facing
	draw_line(Vector2(ax - f * 10, ay), Vector2(ax + f * 10, ay), TEXT, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(ax + f * 14, ay), Vector2(ax + f * 7, ay - 4), Vector2(ax + f * 7, ay + 4)]), TEXT)
	if (game.brush_blocked or game.tray.brush_blocked) and down:
		_text(Vector2(r.position.x - 60, r.position.y - 18), "A lump stops it: crush it", 12, Color("ffcf8a"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 120)


func _draw_hammer() -> void:
	var h := game.hammer
	var over_die := hover == &"die"
	var want := h.busy() or (over_die and game.in_hand <= 0.0 and not game.brushing \
			and (Input.is_key_pressed(KEY_SHIFT) or game.active_tool == &"hammer"))
	if not want:
		return
	var k := tray_scale()
	var target: Vector2
	if h.swinging:
		target = h.blow_in_flight().get("point", game.aim_point)
	elif h.charging:
		target = game.aim_point + game.drift_offset()
	else:
		target = to_tray(pointer) + game.drift_offset()
	var c := to_screen(target)
	# Where it will land: the face's circle on the lumps.
	draw_arc(c, game.cfg.strike_radius * k, 0.0, TAU, 24, Color(1, 1, 1, 0.5), 1.5)
	# The hammer, seen from the side like the die: the hand to the right, the head pulled up and
	# back over it while charging, swinging down onto the circle after release.
	var pose := CraftHammerView.pose_for(h)
	var opts := {}
	if h.swinging:
		opts["trail"] = CraftHammerView.swing_start_pose(h)
	CraftHammerView.draw(self, c, pose, game.cfg.hammer_length * k, opts)
	if h.charging:
		# The charge meter beside the target: it fills as the hammer winds back and turns gold
		# when the blow is full. Holding longer costs nothing.
		var m := Rect2(c.x - 34.0, c.y - 76.0, 12.0, 70.0)
		draw_rect(m, Color(0.05, 0.05, 0.06, 0.9))
		var v := h.charge
		var power := h.power_share(v)
		var col := GOLD if h.in_sweet() else TEXT_DIM.lerp(TEXT, power)
		draw_rect(Rect2(m.position.x, m.end.y - v * m.size.y, m.size.x, v * m.size.y), Color(col, 0.85))
		draw_rect(m, TEXT_DIM, false, 1.0)
		_text(Vector2(m.position.x - 60.0, m.position.y - 6.0), "FULL" if h.in_sweet() else "power %d%%" % roundi(power * 100.0), 12, GOLD if h.in_sweet() else TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 132.0)


func _draw_hand() -> void:
	if game.in_hand <= 0.0:
		return
	var rr := SmeltingFirebox.radius_for(game.in_hand, game.cfg.tray.coal_radius_per_lump) * tray_scale()
	_lump(pointer, rr, 0.77, ORE, 0.0)
	_text(pointer + Vector2(-60, -rr - 8), "Click over the die", 12, TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 120)


func _bar(pos: Vector2, w: float, label: String, value: float, colour: Color, right_text: String) -> float:
	_text(pos + Vector2(0, 14), label, 14, TEXT)
	var bar := Rect2(pos.x, pos.y + 20, w, 10)
	draw_rect(bar, Color(0.05, 0.05, 0.06))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(value, 0.0, 1.0), bar.size.y)), colour)
	_text(Vector2(pos.x, pos.y + 14), right_text, 13, TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, w)
	return 38.0


func _draw_button(r: Rect2, label: String, enabled: bool, hot: bool) -> void:
	draw_rect(r, Color(0.24, 0.2, 0.13) if enabled else Color(0.15, 0.14, 0.16))
	draw_rect(r, (HOVER if hot else Color(0.55, 0.47, 0.32)) if enabled else Color(0.3, 0.3, 0.32), false, 2.0)
	_text(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 6.0), label, 15, TEXT if enabled else TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _draw_panel() -> void:
	var p := panel_rect()
	draw_rect(p, Color(0.1, 0.09, 0.11, 0.9))
	var x := p.position.x + 14
	var w := p.size.x - 28
	var y := p.position.y + 190.0
	var loaded := game.lumps_total - game.bin.size() - (1 if game.in_hand > 0.0 else 0)
	y += _bar(Vector2(x, y), w, "Ore in the die", float(loaded) / maxf(game.lumps_total, 1), ORE, "%d / %d lumps" % [loaded, game.lumps_total])
	y += _bar(Vector2(x, y), w, "Crushed to powder", game.crushed_share(), POWDER_PRESSED, "%d%%  (%d lumps left)" % [roundi(game.crushed_share() * 100.0), game.tray.pieces.size()])
	if game.presses > 0:
		var ev: float = game.last_press.evenness
		var label := "Last press: %d%% even" % roundi(ev * 100.0)
		y += _bar(Vector2(x, y), w, label, ev, GOLD if game.press_fresh else TEXT_DIM, "press %d" % game.presses)
		if not game.press_fresh:
			_text(Vector2(x, y + 12), "Changed since: press again to take it out.", 13, Color("ffcf8a"))
			y += 20
	else:
		_text(Vector2(x, y + 14), "Not pressed yet.", 14, TEXT_DIM)
		y += 24
	var st := game.context.stamina
	if st != null:
		var cap := maxf(st.capacity(), 0.001)
		y += _bar(Vector2(x, y), w, "Working stamina", st.current / cap, Color("5aa0e0"),
				"free (practice)" if game.context.practice else "%d / %d" % [roundi(st.current), roundi(cap)])
	y += 6
	_text(Vector2(x, y + 14), "Time %.1f s  (par %d s for %d units)" % [game.elapsed(), roundi(game.batch_par), roundi(game.batch_units)], 15, TEXT)
	y += 22
	var spd := minf(1.0, game.batch_par / maxf(game.elapsed(), 0.001))
	_text(Vector2(x, y + 14), "Speed so far: %d%%" % roundi(spd * 100.0), 14, TEXT_DIM)
	y += 26
	var tips := [
		"Click the bin, then the die: load ore.",
		"Shift + hold left click: wind the hammer",
		"   back; let go to swing. Full = gold.",
		"Hold left (or right) click: brush.",
		"Space: press. Repeat until even.",
	]
	for tip in tips:
		_text(Vector2(x, y + 14), tip, 13, TEXT_DIM)
		y += 18
	_draw_button(press_button_rect(), "Press (Space)", game.bin.is_empty() and game.in_hand <= 0.0 and not game.pressing(), hover == &"press")
	_draw_button(take_out_rect(), "Take out the compact", game.press_fresh and not game.pressing(), hover == &"take_out")
	_draw_button(put_down_rect(), "Put it down", game.running and not game.pressing(), hover == &"put_down")
	if not game.running and game.result != null:
		var text := "Compact pressed." if not game.result.failed else game.result.fail_text
		if game.result.suspended:
			text = "Put down: it waits under Unfinished work."
		_text(Vector2(x, put_down_rect().position.y - 120.0), text, 16, Color("ffcf8a") if game.result.failed else Color("ffe680"), HORIZONTAL_ALIGNMENT_LEFT, w)
