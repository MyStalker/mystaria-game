class_name SmeltingView
extends Control
## The smelting minigame's picture: bellows, furnace with crucible and the fire bed under it
## (coal pieces, ash and powder grains, the brush), draught needle on the chimney, coal pile, the
## shovel at the mouse, a big thermometer with the band and ideal zone, and the gauges. Reads
## everything from `game`; changes nothing. Layout is relative to `size` (the stage is at least
## 1280 x 620).
##
## The furnace body is the approved painted pack (SmeltingFurnaceArt, drawn behind this node and
## lit by the fire); the fire bed and the crucible chamber map onto the pack's two gameplay
## regions, so the simulation is unchanged, only where it is drawn. The divider and the lower lip
## are drawn over the coal and ash, the interface over everything. Bellows, crucible, coal, ash,
## flames, shovel and brush stay drawn with shapes until their art exists. Without the pack (or
## with `furnace_art_enabled` off) the old all-shapes furnace is drawn.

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
const ASH_COLOUR := Color("9a9590")
const POWDER_COLOUR := Color("3c3434")
const COAL := Color("1e1c1e")
const BACKDROP := Color("161114")

## Off: the all-shapes furnace (comparison captures, a missing pack).
static var furnace_art_enabled := true

var game: SmeltingMinigame
## &"coal", &"firebox", &"bellows" or &"" under the mouse (set by the minigame).
var hover: StringName = &"":
	set(value):
		if value != hover:
			hover = value
			queue_redraw()
## Last mouse position (set by the minigame); the shovel is drawn there.
var pointer := Vector2(-1000, -1000)

var _art: SmeltingFurnaceArt
var _backdrop: ColorRect


func _ready() -> void:
	if furnace_art_enabled and SmeltingFurnaceArt.available():
		# Behind this node's own drawing: the backdrop first, then the furnace.
		_backdrop = ColorRect.new()
		_backdrop.color = BACKDROP
		_backdrop.show_behind_parent = true
		_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_backdrop)
		_art = SmeltingFurnaceArt.new()
		add_child(_art)
		resized.connect(_place_art)
		_place_art()


func has_art() -> bool:
	return _art != null


func _place_art() -> void:
	if _art != null:
		_art.place(art_rect())


## Where the painted furnace's master canvas sits: as tall as the old furnace and chimney,
## centred where the old furnace was.
func art_rect() -> Rect2:
	var area := _r(0.23, 0.02, 0.59, 0.97)
	var aspect := SmeltingFurnaceArt.MASTER.x / SmeltingFurnaceArt.MASTER.y
	var h := minf(area.size.y, area.size.x / aspect)
	var w := h * aspect
	return Rect2(size.x * 0.41 - w * 0.5, area.end.y - h, w, h)


# --- Layout ------------------------------------------------------------------------------------

func _r(x0: float, y0: float, x1: float, y1: float) -> Rect2:
	return Rect2(size.x * x0, size.y * y0, size.x * (x1 - x0), size.y * (y1 - y0))


func coal_rect() -> Rect2: return _r(0.03, 0.72, 0.22, 0.96)


func bellows_rect() -> Rect2:
	var r := _r(0.05, 0.40, 0.20, 0.64)
	if _art == null:
		return r
	# The nozzle (right end, middle) meets the painted inlet; the pipe covers the gap.
	var inlet := _art.to_view(SmeltingFurnaceArt.BELLOWS_INLET)
	r.position.y = inlet.y - r.size.y * 0.5
	r.position.x = minf(r.position.x, inlet.x - r.size.x - 12.0)
	return r


func furnace_rect() -> Rect2:
	return art_rect() if _art != null else _r(0.25, 0.10, 0.57, 0.97)


func chimney_rect() -> Rect2:
	if _art == null:
		return _r(0.38, 0.02, 0.44, 0.10)
	var c := _art.to_view(SmeltingFurnaceArt.CHIMNEY)
	var w := size.x * 0.06
	var h := size.y * 0.08
	return Rect2(c.x - w * 0.5, c.y - h * 0.5, w, h)


## The upper chamber the crucible sits in.
func chamber_rect() -> Rect2:
	if _art != null:
		return _art.to_view_rect(SmeltingFurnaceArt.UPPER)
	var f := furnace_rect()
	var fb := firebox_rect()
	return Rect2(fb.position.x, f.position.y + f.size.y * 0.12, fb.size.x, fb.position.y - f.position.y - f.size.y * 0.12)
func thermo_rect() -> Rect2: return _r(0.62, 0.05, 0.655, 0.88)
func panel_rect() -> Rect2: return _r(0.71, 0.04, 0.985, 0.96)


## The fire bed on screen: as wide as the furnace allows, keeping the firebox's proportions,
## sitting on the furnace floor.
func firebox_rect() -> Rect2:
	if _art != null:
		# The painted fuel bed: the firebox's proportions fitted inside it, on its floor.
		var bed := _art.to_view_rect(SmeltingFurnaceArt.LOWER)
		var bw := bed.size.x
		var bh := bw * game.firebox.height / game.firebox.width
		if bh > bed.size.y:
			bh = bed.size.y
			bw = bh * game.firebox.width / game.firebox.height
		return Rect2(bed.get_center().x - bw * 0.5, bed.end.y - bh, bw, bh)
	var f := furnace_rect()
	var w := f.size.x - 24.0
	var h := w * game.firebox.height / game.firebox.width
	h = minf(h, f.size.y * 0.55)
	w = h * game.firebox.width / game.firebox.height
	return Rect2(f.get_center().x - w * 0.5, f.end.y - 12.0 - h, w, h)


func box_scale() -> float:
	return firebox_rect().size.x / game.firebox.width


## Screen point to firebox units.
func to_box(p: Vector2) -> Vector2:
	var r := firebox_rect()
	return (p - r.position) / box_scale()


## Firebox units to a screen point.
func to_screen(b: Vector2) -> Vector2:
	return firebox_rect().position + b * box_scale()


## What is under a point: &"coal", &"firebox", &"bellows" or &"".
func hit(p: Vector2) -> StringName:
	if coal_rect().has_point(p):
		return &"coal"
	var fb := firebox_rect()
	# The space just above the grate counts too, so coal can be dropped from above.
	if Rect2(fb.position.x, fb.position.y - 40.0, fb.size.x, fb.size.y + 40.0).has_point(p):
		return &"firebox"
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
	if _art == null:
		draw_rect(Rect2(Vector2.ZERO, size), BACKDROP)
	_draw_title()
	_draw_bellows()
	_draw_furnace()
	_draw_coal()
	_draw_thermometer()
	_draw_panel()
	_draw_shovel()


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
	var pipe_end := _art.to_view(SmeltingFurnaceArt.BELLOWS_INLET).x if _art != null else f.position.x
	draw_line(nozzle + Vector2(-r.size.x * 0.12, 0), Vector2(pipe_end, nozzle.y), Color("555055"), 10.0)
	if game.stroke_left > 0.0:
		for i in 3:
			var x := lerpf(nozzle.x, pipe_end, fposmod(game.elapsed() * 4.0 + i / 3.0, 1.0))
			draw_circle(Vector2(x, nozzle.y), 3.0, Color(1, 1, 1, 0.5 * squeeze))
	if hover == &"bellows":
		draw_rect(r, HOVER, false, 2.0)
	_text(Vector2(r.position.x, r.position.y - 10), "SPACE: pump", 16, TEXT)
	_text(Vector2(r.position.x, r.end.y + 20), "Each pump: +%d degrees" % roundi(game.next_pump_heat()), 13, TEXT_DIM)


func _draw_furnace() -> void:
	var f := furnace_rect()
	if _art == null:
		var c := chimney_rect()
		draw_rect(c, BRICK_DARK)
		draw_rect(f, BRICK)
		# Bricks.
		var rows := 14
		for i in rows:
			var y := f.position.y + f.size.y * i / rows
			draw_line(Vector2(f.position.x, y), Vector2(f.end.x, y), BRICK_DARK, 1.0)
			var off := 0.5 if i % 2 == 0 else 0.0
			for j in 6:
				var x := f.position.x + f.size.x * (j + off) / 6.0
				if x > f.position.x and x < f.end.x:
					draw_line(Vector2(x, y), Vector2(x, y + f.size.y / rows), BRICK_DARK, 1.0)
	_draw_draught_dial()

	var fb := firebox_rect()
	var t := game.temperature
	var glow := fire_colour(t)
	var strength := game.fire_strength()
	var chamber := chamber_rect()
	if _art != null:
		_light_art(glow, strength)
		# The painted chamber back is lit by the shader; a faint wash keeps the colour cue.
		draw_rect(chamber, Color(glow, 0.06 + 0.1 * strength))
	else:
		# Chamber above the grate, lit by the fire.
		draw_rect(chamber, SOOT)
		draw_rect(chamber.grow(-3), glow.darkened(0.75 - 0.3 * strength))
	_draw_crucible(chamber, glow)
	_draw_firebox(fb, glow, strength)
	if _art != null:
		_draw_front_pieces()
	if game.message_left > 0.0:
		_text(Vector2(f.position.x - 40, chamber.position.y - 8), game.message, 14, Color("ffcf8a"), HORIZONTAL_ALIGNMENT_CENTER, f.size.x + 80)


func _draw_crucible(chamber: Rect2, glow: Color) -> void:
	var cx := chamber.get_center().x
	var top := chamber.position.y + chamber.size.y * 0.15
	var bot := chamber.end.y - 4.0
	var w_top := chamber.size.x * 0.36
	var w_bot := chamber.size.x * 0.26
	var body := PackedVector2Array([Vector2(cx - w_top / 2, top), Vector2(cx + w_top / 2, top), Vector2(cx + w_bot / 2, bot), Vector2(cx - w_bot / 2, bot)])
	draw_colored_polygon(body, Color("5c5048"))
	# The side the fire is piled under glows hotter; red when it is lopsided enough to crack.
	var b := game.balance
	if absf(b) > 0.05:
		var side := 1.0 if b > 0.0 else -1.0
		var hot := HOT if game.lopsided() else glow
		var a := clampf(absf(b) / maxf(game.cfg.balance_limit, 0.01), 0.0, 1.0) * 0.7
		var edge_top := Vector2(cx + side * w_top / 2, top)
		var edge_bot := Vector2(cx + side * w_bot / 2, bot)
		draw_colored_polygon(PackedVector2Array([edge_top, edge_bot, Vector2(cx, bot), Vector2(cx, top)]), Color(hot, a))
	var melt := game.melt
	var liquid_top := lerpf(bot - 4, top + 6, 0.25 + 0.6 * melt)
	var k := inverse_lerp(top, bot, liquid_top)
	var half_w := lerpf(w_top, w_bot, k) / 2 - 4
	draw_colored_polygon(PackedVector2Array([Vector2(cx - half_w, liquid_top), Vector2(cx + half_w, liquid_top), Vector2(cx + w_bot / 2 - 4, bot - 4), Vector2(cx - w_bot / 2 + 4, bot - 4)]), Color("6a6a70").lerp(Color("ffb347"), melt))
	for i in 4:
		var al := clampf(1.0 - melt * 1.4 + i * 0.05, 0.0, 1.0)
		if al > 0.02:
			draw_circle(Vector2(cx - half_w * 0.6 + i * half_w * 0.4, liquid_top - 4), 7.0 * al + 2.0, Color("7d7672").lerp(glow, melt))
	draw_polyline(body + PackedVector2Array([body[0]]), Color("2d2622"), 3.0)
	if game.lopsided():
		_text(Vector2(chamber.position.x, top - 6), "Uneven heat!", 14, HOT, HORIZONTAL_ALIGNMENT_CENTER, chamber.size.x)


func _draw_firebox(fb: Rect2, glow: Color, strength: float) -> void:
	var box := game.firebox
	var k := box_scale()
	if _art == null:
		draw_rect(fb, Color("120c0a"))
	# Heat across the bed: a glow strip along the grate where the coal is.
	var strips := box.heat_strips(24)
	var sw := fb.size.x / strips.size()
	for i in strips.size():
		var a := strips[i] * (0.25 + 0.45 * strength)
		draw_rect(Rect2(fb.position.x + i * sw, fb.position.y, sw + 1.0, fb.size.y), Color(glow, a * (0.22 if _art != null else 0.35)))
		draw_rect(Rect2(fb.position.x + i * sw, fb.position.y - 6.0, sw + 1.0, 6.0), Color(glow, a))
	# Settled dust: ash (grey) and powder (black), grain by grain.
	var cw := box.column_width()
	var gh := game.cfg.grain_height
	for i in box.columns.size():
		var col: Array = box.columns[i]
		for j in col.size():
			var jitter := fposmod(i * 0.37 + j * 0.61, 1.0) - 0.5
			var centre := Vector2((i + 0.5 + jitter * 0.3) * cw, box.height - (j + 0.5) * gh)
			draw_circle(to_screen(centre), gh * 0.62 * k, ASH_COLOUR if col[j] == SmeltingFirebox.ASH else POWDER_COLOUR)
	for gr in box.falling:
		draw_circle(to_screen(gr.pos), gh * 0.45 * k, ASH_COLOUR if gr.kind == SmeltingFirebox.ASH else POWDER_COLOUR)
	# Coal pieces, glowing by the fire.
	var flick_t := game.elapsed()
	for p in box.pieces:
		var c := to_screen(p.pos)
		var r := p.r * k
		var heavy := p.fuel > game.cfg.brush_push_max_fuel
		var pts := PackedVector2Array()
		for s in 7:
			var a := TAU * s / 7.0 + p.look * 3.0
			var rr := r * (0.86 + 0.14 * sin(a * 3.0 + p.look * 9.0))
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, COAL.lerp(glow.darkened(0.2), 0.35 + 0.25 * sin(flick_t * 5.0 + p.look * 20.0) * strength))
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color("0c0a0a") if not heavy else Color("5a4a40"), 1.5 if not heavy else 2.5)
		draw_circle(c + Vector2(-r * 0.25, -r * 0.25), r * 0.28, glow.lightened(0.1) * Color(1, 1, 1, 0.55 * strength))
	# Flames rising from the bed through the grate.
	var lean := clampf(game.draught_push / 10.0, -1.0, 1.0) if game.draught_amplitude > 0.0 else 0.0
	for i in strips.size():
		if strips[i] < 0.15:
			continue
		var x := fb.position.x + (i + 0.5) * sw
		var flick := 0.75 + 0.25 * sin(flick_t * 9.0 + i * 1.9)
		var h := 28.0 * strips[i] * strength * flick
		draw_colored_polygon(PackedVector2Array([Vector2(x - sw * 0.6, fb.position.y), Vector2(x + lean * 8.0, fb.position.y - h), Vector2(x + sw * 0.6, fb.position.y)]), Color(glow, 0.8))
	# The brush.
	if game.brushing:
		_draw_brush()
	# Walls and grate (the painted furnace has its own).
	if _art == null:
		draw_rect(fb, Color("2d2622"), false, 3.0)
		for i in 9:
			var gx := fb.position.x + fb.size.x * (i + 0.5) / 9.0
			draw_line(Vector2(gx - 8, fb.position.y), Vector2(gx + 8, fb.position.y), Color("4a4448"), 3.0)
	if hover == &"firebox":
		draw_rect(fb.grow(3), HOVER, false, 1.5)


## Firelight on the painted furnace: colour and strength from the fire, each half of the bed by
## how much heat it holds.
func _light_art(glow: Color, strength: float) -> void:
	var strips := game.firebox.heat_strips(24)
	var left := 0.0
	var right := 0.0
	var half := strips.size() / 2
	for i in strips.size():
		if i < half:
			left += strips[i]
		else:
			right += strips[i]
	left /= maxf(half, 1)
	right /= maxf(strips.size() - half, 1)
	_art.set_fire(glow, strength, clampf(left, 0.0, 1.0), clampf(right, 0.0, 1.0), clampf(0.3 + 0.7 * game.melt, 0.0, 1.0) * strength)


## The divider and the lower lip, over the coal and ash (art pack layering), lit like the frame.
func _draw_front_pieces() -> void:
	var k := _art.scale.x
	for piece: Array in [[_art.divider, SmeltingFurnaceArt.DIVIDER_ORIGIN], [_art.lip, SmeltingFurnaceArt.LIP_ORIGIN]]:
		var tex: Texture2D = piece[0]
		var origin: Vector2 = piece[1]
		var rect := Rect2(_art.to_view(origin), tex.get_size() * k)
		draw_texture_rect(tex, rect, false, _art.modulate_at(origin + tex.get_size() * 0.5))


func _draw_brush() -> void:
	var head := game.brush_head()
	var r := Rect2(to_screen(head.position), head.size * box_scale())
	var down := game.brush_down()
	var facing := game.brush_facing
	# Handle leans back from the way it sweeps.
	var top := r.get_center() + Vector2(-facing * r.size.x * 0.9, -r.size.y * 3.2)
	draw_line(r.get_center() + Vector2(0, -r.size.y * 0.4), top, Color("8a6a40"), 4.0)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, r.size.y * 0.45), Color("6a4a2a"))
	var bristle := Color("d8c48a") if down else Color("a89870")
	for i in 7:
		var x := r.position.x + r.size.x * (i + 0.5) / 7.0
		draw_line(Vector2(x, r.position.y + r.size.y * 0.45), Vector2(x - facing * 3.0 * (1.0 if down else 0.3), r.end.y), bristle, 2.0)
	if game.firebox.brush_blocked and down:
		_text(Vector2(r.position.x - 40, r.position.y - 6), "Too heavy: smack it", 12, Color("ffcf8a"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 80)
	elif game.firebox.brush_jammed and down:
		_text(Vector2(r.position.x - 40, r.position.y - 6), "Too much coal to shove", 12, Color("ffcf8a"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 80)
	# Which way it sweeps.
	var ay := r.position.y - 14.0
	var ax := r.get_center().x
	draw_line(Vector2(ax - facing * 10, ay), Vector2(ax + facing * 10, ay), TEXT, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(ax + facing * 14, ay), Vector2(ax + facing * 7, ay - 4), Vector2(ax + facing * 7, ay + 4)]), TEXT)


## The draught: a needle on the chimney showing which way it is pushing the heat right now.
func _draw_draught_dial() -> void:
	var c := chimney_rect()
	var rad := minf(size.y * 0.055, 34.0)
	var centre := Vector2(c.end.x + size.x * 0.05, c.get_center().y + 4)
	if _art != null:
		# Clear of the painted cornice: up and to the right of the chimney cap.
		var art := art_rect()
		centre = Vector2(art.end.x - rad - 4.0, art.position.y + rad + 18.0)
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


func _draw_coal() -> void:
	var r := coal_rect()
	var count := game.consumable_count(&"coal")
	var pile := mini(count, 15) if not game.context.practice else 15
	for i in pile:
		var row := 0
		var idx := i
		var per := 5
		while idx >= per and per > 1:
			idx -= per
			per -= 1
			row += 1
		var x := r.position.x + r.size.x * 0.15 + (idx + row * 0.5) * r.size.x * 0.15
		var y := r.end.y - 18 - row * 14
		draw_circle(Vector2(x, y), 11.0, COAL)
		draw_circle(Vector2(x - 3, y - 3), 4.0, Color("3a383c"))
	if hover == &"coal":
		draw_rect(r, HOVER, false, 2.0)
	var label := "Hold left click: scoop coal" + (" (practice)" if game.context.practice else " (%d left)" % count)
	_text(Vector2(r.position.x, r.position.y + 2), label, 14, TEXT)


## The shovel at the mouse: its load, and (over the fire bed) where the coal would land. A worse
## shovel's blade swings away from the mouse; coal lands under the blade.
func _draw_shovel() -> void:
	if pointer.x < 0.0 or game.brushing:
		return
	var k := box_scale()
	var blade_x := pointer.x
	var over_bed := hover == &"firebox"
	if over_bed:
		blade_x = to_screen(Vector2(game.landing_x(to_box(pointer).x), 0)).x
	else:
		blade_x += game.shovel_offset() * game.cfg.shovel_drop_sway * k
	var blade := Rect2(blade_x - 22, pointer.y - 8, 44, 14)
	draw_line(Vector2(pointer.x + 30, pointer.y - 60), Vector2(blade_x, blade.position.y + 4), Color("8a6a40"), 5.0)
	draw_rect(blade, Color("8a8e92"))
	draw_rect(blade, Color("4a4e52"), false, 2.0)
	var n := game.shovel_load.size()
	for i in n:
		var f: float = game.shovel_load[i]
		var rr := SmeltingFirebox.radius_for(f, game.cfg.coal_radius_per_lump) * k * 0.8
		var x := blade.position.x + 6 + fposmod(i * 9.0, blade.size.x - 12.0)
		var y := blade.position.y - rr * 0.7 - (i / 5) * rr
		draw_circle(Vector2(x, y), rr, COAL)
	if over_bed and n > 0:
		var fb := firebox_rect()
		draw_dashed_line(Vector2(blade_x, blade.end.y), Vector2(blade_x, fb.end.y), Color(1, 0.9, 0.6, 0.5), 2.0, 6.0)
	if game.shovel_swing > 0.0:
		# Where the mouse is: the blade swings either side of this.
		draw_line(Vector2(pointer.x, pointer.y + 10), Vector2(pointer.x, pointer.y + 20), Color("e8b923"), 2.0)
	var cap := "%.1f / %.1f lumps" % [game.shovel_fuel(), game.shovel_capacity]
	_text(Vector2(blade.position.x - 20, blade.end.y + 16), cap, 12, TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, blade.size.x + 40)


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


## Fire balance: where the heat sits across the bed, with the safe zone marked.
func _balance_bar(pos: Vector2, w: float) -> float:
	_text(pos + Vector2(0, 14), "Fire balance", 14, TEXT)
	var bar := Rect2(pos + Vector2(0, 20), Vector2(w, 14))
	draw_rect(bar, Color("2a2328"))
	var lim := game.cfg.balance_limit
	var safe := Rect2(bar.position.x + bar.size.x * (0.5 - lim * 0.5), bar.position.y, bar.size.x * lim, bar.size.y)
	draw_rect(safe, Color("3f5a3a"))
	var mx := bar.position.x + bar.size.x * (0.5 + 0.5 * clampf(game.balance, -1.0, 1.0))
	draw_rect(Rect2(mx - 3, bar.position.y - 2, 6, bar.size.y + 4), HOT if game.lopsided() else TEXT)
	var side := "even" if absf(game.balance) < 0.08 else ("left" if game.balance < 0.0 else "right")
	_text(Vector2(pos.x, pos.y + 14), side, 13, TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, w)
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
	y += _bar(Vector2(x, y), w, "Fuel in the bed", game.fuel / cfg.fuel_gauge_lumps, Color("c86a2a"),
			"%.1f lumps" % game.fuel, game.fuel < cfg.fuel_low_warning_lumps)
	y += _bar(Vector2(x, y), w, "Ash and powder", 1.0 - game.airflow(), Color("8c8784"),
			"pumps at %d%%" % roundi(game.airflow() * 100.0), game.airflow() <= 0.7)
	y += _balance_bar(Vector2(x, y), w)
	y += _bar(Vector2(x, y), w, "Uneven heat", game.uneven_seconds / cfg.uneven_seconds_to_fail, HOT,
			"%.1f / %d s" % [game.uneven_seconds, roundi(cfg.uneven_seconds_to_fail)], game.lopsided())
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
		"Hold left click on the coal, click the bed to drop.",
		"Keep the coal even across the bed.",
		"Hold right click to brush away ash.",
		"Shift + left click smacks big lumps.",
	]
	for tip in tips:
		_text(Vector2(x, y + 14), tip, 13, TEXT_DIM)
		y += 18
	if not game.running and game.result != null:
		y += 10
		var text := "Melt complete." if not game.result.failed else game.result.fail_text
		_text(Vector2(x, y + 16), text, 16, Color("ffcf8a") if game.result.failed else Color("ffe680"), HORIZONTAL_ALIGNMENT_LEFT, w)
