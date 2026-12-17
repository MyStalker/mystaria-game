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
## are drawn over the coal and ash, the interface over everything.
##
## Over the pilot (S09-smelting): the workshop backdrop behind everything; the painted bellows
## (stationary frame, leather squeezing toward its centreline through each stroke); coal pieces,
## ash and the coal pile from the coal and ash sets; the crucible stack (rear wall, liquid rising
## with the melt, front wall); the shovel and brush as assembled art at the mouse; the heat gauge
## frame and tintable strip with live bands, ticks and numbers; the draught dial with a turning
## needle; and the forge fire effects (SmeltingFx: per-coal glows and flames, shared flames,
## embers, smoke, the pump gust). All of it reads the simulation and changes nothing. Without the
## pack (or with `furnace_art_enabled` off) the old all-shapes furnace is drawn.

const BRICK := Color("6b3a2a")
const BRICK_DARK := Color("3d2119")
const SOOT := Color("1c1412")
const TEXT := UiTokens.TEXT
const TEXT_DIM := UiTokens.TEXT_DIM
const BAND := Color("c9a04a")
const COLD := Color("4a5a78")
const HOT := Color("d64541")
const MELT := Color("f08a24")
const HOVER := Color(1.0, 0.95, 0.7, 0.9)
const ASH_COLOUR := Color("9a9590")
const POWDER_COLOUR := Color("3c3434")
const COAL := Color("1e1c1e")
const BACKDROP := Color("161114")
## Cracks on damaged coal: Morrie's registered crack overlays (SmeltingExtrasArt) on the painted
## coal; drawn in code (a dark split with a hot line down its middle) without them.
const CRACK := Color(0.04, 0.03, 0.03, 0.95)
const CRACK_GLOW := Color(1.0, 0.55, 0.2, 0.85)
const HAMMER_GOLD := Color("ffd84a")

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

## The forge fire effects (null without the painted furnace).
var fx: SmeltingFx

var _art: SmeltingFurnaceArt
var _backdrop: Control
## One-shot painted sprites in flight (hammer impact, a broken lump's puff, a spill's puff):
## [stem, box point, age s, life s, size in box px]. Presentation only.
var _oneshots: Array = []
var _seen_swings := 0
var _seen_spills := 0


func _ready() -> void:
	if furnace_art_enabled and SmeltingFurnaceArt.available():
		# Behind this node's own drawing: the backdrop first, then the furnace.
		var painted := UiTheme.tex(UiTokens.SMELT_BACKDROP)
		if painted != null:
			var tr := TextureRect.new()
			tr.texture = painted
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			_backdrop = tr
		else:
			var cr := ColorRect.new()
			cr.color = BACKDROP
			_backdrop = cr
		_backdrop.show_behind_parent = true
		_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_backdrop)
		_art = SmeltingFurnaceArt.new()
		add_child(_art)
		resized.connect(_place_art)
		_place_art()
		if game != null:
			fx = SmeltingFx.new(game)


## Steps the fire effects by `dt` minigame seconds (called from the minigame's tick, so the Guide
## pause and the speed slider apply) and redraws. Reads the simulation only.
func advance_fx(dt: float) -> void:
	if fx != null:
		fx.reduced = AccessibilitySettings.reduced_effects()
		fx.step(dt)
	_step_oneshots(dt)
	queue_redraw()


## Watches the simulation for a landed blow and for coal spilled off the shovel, and plays the
## painted burst or puff there (reads only; reduced effects skip them).
func _step_oneshots(dt: float) -> void:
	for s in _oneshots:
		s[2] += dt
	_oneshots = _oneshots.filter(func(s: Array) -> bool: return s[2] < s[3])
	if game == null or not props():
		return
	var reduced := AccessibilitySettings.reduced_effects()
	if game.hammer_swings != _seen_swings:
		_seen_swings = game.hammer_swings
		var blow: Dictionary = game.last_blow
		if not reduced and not blow.is_empty() and int(blow.get("damaged", 0)) > 0:
			var at: Vector2 = blow.get("point", Vector2.ZERO)
			var r: float = game.cfg.hammer_head_radius
			_oneshots.append(["coal_hammer_impact", at + Vector2(0, -r * 0.4), 0.0, SmeltingExtrasArt.IMPACT_LIFE, r * 4.0])
			if int(blow.get("broken", 0)) > 0:
				_oneshots.append(["coal_ash_puff", at + Vector2(0, -r), 0.0, SmeltingExtrasArt.PUFF_LIFE, r * 5.0])
	var spills := game.spilled_on_floor + game.spilled_into_bed
	if spills != _seen_spills:
		if spills > _seen_spills and not reduced and game.shovel != null:
			var at := to_box(pointer)
			_oneshots.append(["coal_spill_puff", Vector2(clampf(at.x, 0.0, game.firebox.width), minf(at.y, game.firebox.height)), 0.0, SmeltingExtrasArt.PUFF_LIFE, game.cfg.hammer_head_radius * 5.0])
		_seen_spills = spills


## The one-shot sprites: each grows a little and fades over its life.
func _draw_oneshots() -> void:
	var k := box_scale()
	for s in _oneshots:
		var tex := SmeltingExtrasArt.tex(s[0])
		if tex == null:
			continue
		var f: float = clampf(s[2] / s[3], 0.0, 1.0)
		var w: float = s[4] * k * (0.85 + 0.3 * f)
		var h := w * tex.get_height() / tex.get_width()
		var c := to_screen(s[1])
		draw_texture_rect(tex, Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h)), false, Color(1, 1, 1, (1.0 - f) * (1.0 - f)))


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


## The coal pile: where the simulation has it (SmeltingConfig.coal_pile_rect, firebox units), so
## the shovel scoops where the pile is drawn.
func coal_rect() -> Rect2:
	if game == null or game.shovel == null or size.x <= 0.0:
		return _r(0.03, 0.72, 0.22, 0.96)
	var pr := game.shovel.pile_rect
	var a := to_screen(pr.position)
	return Rect2(a, pr.size * box_scale())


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
## The heat gauge's strip (the painted frame goes round it).
func thermo_rect() -> Rect2:
	return _r(0.628, 0.1, 0.652, 0.84) if props() else _r(0.62, 0.05, 0.655, 0.88)


func panel_rect() -> Rect2:
	return _r(0.72, 0.04, 0.985, 0.96) if props() else _r(0.71, 0.04, 0.985, 0.96)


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

## True when the props art (bellows, coal, ash, crucible, tools, gauges) is drawn: with the
## painted furnace.
func props() -> bool:
	return _art != null


func _draw() -> void:
	if game == null or game.cfg == null:
		return
	if _art == null:
		draw_rect(Rect2(Vector2.ZERO, size), BACKDROP)
	_draw_title()
	_draw_bellows()
	_draw_furnace()
	_draw_coal()
	_draw_oneshots()
	_draw_thermometer()
	_draw_panel()
	_draw_bed_hint()
	_draw_shovel()
	_draw_hammer()


func _font() -> Font:
	return UiTheme.ui_font()


func _text(pos: Vector2, s: String, font_size: int = UiTokens.MINIGAME_TEXT_SMALL, colour: Color = TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(_font(), pos, s, align, width, font_size, colour)


func _draw_title() -> void:
	var ctx := game.context
	var name := ctx.recipe.display_name if ctx.recipe else "Smelting"
	draw_string(UiTheme.heading_font(), Vector2(size.x * 0.02, 32), "Smelting: %s" % name, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTokens.MINIGAME_TITLE, TEXT)
	var kit := PackedStringArray()
	for role: StringName in [&"bellows", &"furnace", &"shovel"]:
		kit.append(ctx.implement(role).describe())
	_text(Vector2(size.x * 0.02, 56), "  ".join(kit), UiTokens.MINIGAME_TEXT_SMALL, TEXT_DIM)


## Bellows compression through the stroke: 0 at rest, 1 halfway, back to 0.
func bellows_squeeze() -> float:
	if game.stroke_left > 0.0:
		var k := 1.0 - game.stroke_left / game.cfg.pump_stroke_seconds
		return sin(k * PI)
	return 0.0


## Where the bellows art is drawn: [origin, scale] mapping its canvas to the view, the nozzle on
## the painted inlet. Empty without the art.
func bellows_art_xform() -> Array:
	if _art == null or UiTheme.tex(UiTokens.SMELT_BELLOWS_FRAME) == null:
		return []
	var r := bellows_rect()
	var inlet := _art.to_view(SmeltingFurnaceArt.BELLOWS_INLET)
	var nozzle := UiTokens.SMELT_BELLOWS_NOZZLE
	var k := (inlet.x - r.position.x) / (nozzle.x - 17.0)
	return [inlet - nozzle * k, k]


func _draw_bellows() -> void:
	var r := bellows_rect()
	var squeeze := bellows_squeeze()
	var xf := bellows_art_xform()
	if xf.is_empty():
		_draw_bellows_shapes(r, squeeze)
	else:
		var origin: Vector2 = xf[0]
		var k: float = xf[1]
		var cy := UiTokens.SMELT_BELLOWS_NOZZLE.y
		# Leather: squeezed toward its centreline, cross-fading to the compressed painting.
		var h_exp := lerpf(1.0, UiTokens.SMELT_BELLOWS_SQUEEZE, squeeze)
		var w := smoothstep(0.25, 0.85, squeeze)
		var lit := Color(1, 1, 1)
		for layer: Array in [[UiTokens.SMELT_BELLOWS_EXPANDED, h_exp, clampf((1.0 - w) * 2.0, 0.0, 1.0)],
				[UiTokens.SMELT_BELLOWS_COMPRESSED, h_exp / UiTokens.SMELT_BELLOWS_SQUEEZE, clampf(w * 2.0, 0.0, 1.0)]]:
			var tex := UiTheme.tex(layer[0])
			if tex == null or layer[2] <= 0.0:
				continue
			draw_set_transform(origin + Vector2(0, cy * k), 0.0, Vector2(k, k * layer[1]))
			draw_texture(tex, Vector2(0, -cy), Color(lit, layer[2]))
		draw_set_transform(origin, 0.0, Vector2(k, k))
		draw_texture(UiTheme.tex(UiTokens.SMELT_BELLOWS_FRAME), Vector2.ZERO)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	if hover == &"bellows":
		draw_rect(r, HOVER, false, 2.0)
	_text(Vector2(r.position.x, r.position.y - 10), "SPACE: pump", UiTokens.MINIGAME_TEXT, TEXT)
	_text(Vector2(r.position.x, r.end.y + 22), "Each pump: +%d degrees" % roundi(game.next_pump_heat()), UiTokens.MINIGAME_TEXT_SMALL, TEXT_DIM)


func _draw_bellows_shapes(r: Rect2, squeeze: float) -> void:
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
	if not _draw_crucible_art(chamber, glow):
		_draw_crucible(chamber, glow)
	_draw_firebox(fb, glow, strength)
	if _art != null:
		if fx != null:
			var xf := bellows_art_xform()
			var from := _art.to_view(SmeltingFurnaceArt.BELLOWS_INLET)
			if not xf.is_empty():
				from = xf[0] + UiTokens.SMELT_BELLOWS_NOZZLE * float(xf[1])
			fx.draw_gust(self, from, fb)
		_draw_front_pieces()
	if game.message_left > 0.0:
		_text(Vector2(f.position.x - 40, chamber.position.y - 8), game.message, UiTokens.MINIGAME_TEXT, Color("ffcf8a"), HORIZONTAL_ALIGNMENT_CENTER, f.size.x + 80)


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
		_text(Vector2(chamber.position.x, top - 6), "Uneven heat!", UiTokens.MINIGAME_TEXT, HOT, HORIZONTAL_ALIGNMENT_CENTER, chamber.size.x)


## Where the crucible stack's 1312x1199 canvas sits on screen: [origin, scale].
func crucible_xform(chamber: Rect2) -> Array:
	var canvas := UiTokens.SMELT_CRUCIBLE_CANVAS
	var h := chamber.size.y * 0.8
	var k := h / canvas.y
	return [Vector2(chamber.get_center().x - canvas.x * k * 0.5, chamber.end.y - 4.0 - h), k]


## Where the rear wall goes on screen for a crucible at `origin` drawn at scale `k`: widened and
## squashed to the front's perspective so the two rims meet as one (UiTokens.SMELT_CRUCIBLE_REAR_FIT).
func crucible_rear_rect(origin: Vector2, k: float) -> Rect2:
	var fit: Array = UiTokens.SMELT_CRUCIBLE_REAR_FIT
	var canvas := UiTokens.SMELT_CRUCIBLE_CANVAS
	return Rect2(origin + Vector2(fit[2], fit[3]) * k, Vector2(canvas.x * fit[0], canvas.y * fit[1]) * k)


## Liquid surface in the crucible canvas for the current melt: its rect (canvas px).
func crucible_liquid_rect() -> Rect2:
	var m := clampf(game.melt, 0.0, 1.0)
	var top := lerpf(UiTokens.SMELT_CRUCIBLE_LIQUID_TOP_EMPTY, UiTokens.SMELT_CRUCIBLE_LIQUID_TOP_FULL, m)
	# Lower in the crucible the cavity is narrower.
	var w := UiTokens.SMELT_CRUCIBLE_LIQUID_SIZE.x * lerpf(0.9, 1.0, m)
	var h := w * UiTokens.SMELT_CRUCIBLE_LIQUID_SIZE.y / UiTokens.SMELT_CRUCIBLE_LIQUID_SIZE.x
	return Rect2(UiTokens.SMELT_CRUCIBLE_CANVAS.x * 0.5 - w * 0.5, top, w, h)


## The crucible stack: rear wall, the charge and its liquid, front wall. The front wall hides the
## liquid below the rim, so the pool shows more as the melt rises. False without the art.
func _draw_crucible_art(chamber: Rect2, glow: Color) -> bool:
	if not props():
		return false
	var rear := UiTheme.tex(UiTokens.SMELT_CRUCIBLE_REAR)
	# The joined front fades its horn tips into the rear's rim; the original front is the fallback.
	var front := UiTheme.tex(UiTokens.SMELT_CRUCIBLE_FRONT_JOINED)
	if front == null:
		front = UiTheme.tex(UiTokens.SMELT_CRUCIBLE_FRONT)
	var liquid := UiTheme.tex(UiTokens.SMELT_CRUCIBLE_LIQUID)
	if rear == null or front == null or liquid == null:
		return false
	var xf := crucible_xform(chamber)
	var origin: Vector2 = xf[0]
	var k: float = xf[1]
	var canvas := UiTokens.SMELT_CRUCIBLE_CANVAS
	var lit := _art.modulate_at(SmeltingFurnaceArt.UPPER.get_center())
	draw_texture_rect(rear, crucible_rear_rect(origin, k), false, lit)
	var melt := clampf(game.melt, 0.0, 1.0)
	var lr := crucible_liquid_rect()
	# The solid charge: Morrie's registered billet (solid, slumping, a trace, then gone) in the
	# crucible canvas, under the pool; the old stand-in lumps without it.
	var billet := SmeltingExtrasArt.billet_stem(melt)
	var billet_tex := SmeltingExtrasArt.tex(billet) if billet != "" else null
	if billet_tex != null:
		var bc := SmeltingExtrasArt.BILLET_CANVAS
		var warm := Color.WHITE.lerp(glow, melt * 0.35) * Color(lit.r, lit.g, lit.b)
		draw_texture_rect(billet_tex, Rect2(origin + bc.position * k, bc.size * k), false, warm)
	elif melt < 0.98 and SmeltingExtrasArt.tex(SmeltingExtrasArt.BILLET_STAGES[0]) == null:
		var lump := UiTheme.tex(UiTokens.SMELT_ASH[0])
		if lump != null:
			for i in 3:
				var s := (1.0 - melt) * 260.0 * (1.0 - 0.15 * i)
				var c := Vector2(canvas.x * (0.36 + 0.14 * i), lr.position.y + 30.0 - s * 0.2)
				draw_set_transform(origin + c * k, -0.3 + 0.35 * i, Vector2.ONE * (s * k / lump.get_size().x))
				draw_texture(lump, -lump.get_size() * 0.5, Color(0.55, 0.57, 0.62).lerp(glow, melt * 0.6) * Color(lit.r, lit.g, lit.b))
			draw_set_transform_matrix(Transform2D.IDENTITY)
	# The pool: grey and dull at first, glowing as it melts, with a slow swirl.
	var molten := Color(0.6, 0.62, 0.68).lerp(Color(1.0, 0.78, 0.5), melt)
	var screen := Rect2(origin + lr.position * k, lr.size * k)
	draw_texture_rect(liquid, screen, false, molten)
	var swirl := 0.0 if fx == null or fx.reduced else 0.5 + 0.5 * sin(game.elapsed() * 1.3)
	if swirl > 0.0:
		draw_set_transform(screen.get_center(), 0.0, Vector2(-1, 1))
		draw_texture_rect(liquid, Rect2(-screen.size * 0.5, screen.size), false, Color(molten, 0.25 * swirl))
		draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_texture_rect(front, Rect2(origin, canvas * k), false, lit)
	# The side the fire is piled under glows hotter; red when it is lopsided enough to crack.
	var b := game.balance
	var glow_tex := UiTheme.tex(UiTokens.SMELT_FX_GLOW)
	if absf(b) > 0.05 and glow_tex != null:
		var side := 1.0 if b > 0.0 else -1.0
		var a := clampf(absf(b) / maxf(game.cfg.balance_limit, 0.01), 0.0, 1.0) * 0.75
		var hot := HOT if game.lopsided() else glow
		var gs := Vector2(canvas.x * 0.5, canvas.y * 0.55) * k
		var gc := origin + Vector2(canvas.x * (0.5 + 0.3 * side), canvas.y * 0.68) * k
		draw_texture_rect(glow_tex, Rect2(gc - gs * 0.5, gs), false, Color(hot, a))
	if game.lopsided():
		_text(Vector2(chamber.position.x, origin.y + 4), "Uneven heat!", UiTokens.MINIGAME_TEXT, HOT, HORIZONTAL_ALIGNMENT_CENTER, chamber.size.x)
	return true


func _draw_firebox(fb: Rect2, glow: Color, strength: float) -> void:
	var box := game.firebox
	var k := box_scale()
	var art := props()
	if _art == null:
		draw_rect(fb, Color("120c0a"))
	var strips := box.heat_strips(24)
	var sw := fb.size.x / strips.size()
	var to_scr := Callable(self, "to_screen")
	if fx != null:
		fx.draw_glows(self, to_scr, k)
	else:
		# Heat across the bed: a glow strip along the grate where the coal is.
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
			_draw_grain(to_screen(centre), gh * 0.62 * k, col[j], i * 7 + j * 3, art)
	for gr in box.falling:
		_draw_grain(to_screen(gr.pos), gh * 0.45 * k, gr.kind, int(gr.pos.x * 13.0), art)
	# Coal pieces, glowing by the fire.
	var flick_t := game.elapsed()
	for p in box.pieces:
		var c := to_screen(p.pos)
		var r := p.r * k
		var heavy := p.fuel > game.cfg.brush_push_max_fuel
		if art and _draw_coal_art(p, c, r, glow, strength, heavy, flick_t):
			if not _draw_crack_art(p, c, r):
				_draw_cracks(p, c, r)
			continue
		var pts := PackedVector2Array()
		for s in 7:
			var a := TAU * s / 7.0 + p.look * 3.0
			var rr := r * (0.86 + 0.14 * sin(a * 3.0 + p.look * 9.0))
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, COAL.lerp(glow.darkened(0.2), 0.35 + 0.25 * sin(flick_t * 5.0 + p.look * 20.0) * strength))
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color("0c0a0a") if not heavy else Color("5a4a40"), 1.5 if not heavy else 2.5)
		draw_circle(c + Vector2(-r * 0.25, -r * 0.25), r * 0.28, glow.lightened(0.1) * Color(1, 1, 1, 0.55 * strength))
		_draw_cracks(p, c, r)
	if fx != null:
		fx.draw_shared(self, to_scr, k, Callable(box, "surface_y"))
		fx.draw_flames(self, to_scr, k)
		fx.draw_embers(self, to_scr, k)
	else:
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
	if fx != null:
		fx.draw_smoke(self, to_scr, k)
	# Walls and grate (the painted furnace has its own).
	if _art == null:
		draw_rect(fb, Color("2d2622"), false, 3.0)
		for i in 9:
			var gx := fb.position.x + fb.size.x * (i + 0.5) / 9.0
			draw_line(Vector2(gx - 8, fb.position.y), Vector2(gx + 8, fb.position.y), Color("4a4448"), 3.0)
	if hover == &"firebox":
		draw_rect(fb.grow(3), HOVER, false, 1.5)


## One grain of dust: an ash fragment (grey) or a fleck of coal powder (black).
func _draw_grain(c: Vector2, r: float, kind: int, pick: int, art: bool) -> void:
	var tex: Texture2D = null
	if art:
		var ids: Array = UiTokens.SMELT_ASH if kind == SmeltingFirebox.ASH else UiTokens.SMELT_DUST
		tex = UiTheme.tex(ids[absi(pick) % ids.size()])
	if tex == null:
		draw_circle(c, r, ASH_COLOUR if kind == SmeltingFirebox.ASH else POWDER_COLOUR)
		return
	var s := r * 2.5
	var tint := Color(0.78, 0.76, 0.74) if kind == SmeltingFirebox.ASH else Color(0.4, 0.37, 0.37)
	draw_texture_rect(tex, Rect2(c - Vector2(s, s * 0.8) * 0.5, Vector2(s, s * 0.8)), false, tint)


## A coal piece from the painted coal set, warmed by its own heat. False without the art.
func _draw_coal_art(p: SmeltingFirebox.Piece, c: Vector2, r: float, glow: Color, strength: float, heavy: bool, t: float) -> bool:
	var tex := UiTheme.tex(coal_id(p))
	if tex == null:
		return false
	var heat := strength
	if fx != null:
		var state: SmeltingFx.Coal = fx.coals.get(p)
		heat = state.heat if state != null else 0.0
	_coal_sprite(tex, c, r, (p.look - 0.5) * 0.7, p.look > 0.5)
	var flick := 1.0 if fx != null and fx.reduced else 0.85 + 0.15 * sin(t * 5.0 + p.look * 20.0)
	var a := clampf(heat, 0.0, 1.0) * 0.42 * flick
	if a > 0.02:
		_coal_sprite(tex, c, r, (p.look - 0.5) * 0.7, p.look > 0.5, Color(glow.lightened(0.15), a))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if heavy:
		# Too heavy to brush: a rim (the brush stops against it). Morrie's painted oversize rim,
		# faint so it marks without hiding the coal; the drawn pale ring without it.
		var rim := SmeltingExtrasArt.tex("smelt_guide_oversize_rim")
		if rim != null:
			var s := r * 2.5
			draw_texture_rect(rim, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, 0.55))
		else:
			draw_arc(c, r * 1.02, 0, TAU, 24, Color(0.9, 0.8, 0.65, 0.45), 2.0)
	return true


func _coal_sprite(tex: Texture2D, c: Vector2, r: float, rot: float, flip: bool, colour := Color.WHITE) -> void:
	var sz := tex.get_size()
	var k := (r * 2.3) / maxf(sz.x, sz.y)
	draw_set_transform(c, rot, Vector2(-k if flip else k, k))
	draw_texture(tex, -sz * 0.5, colour)
	draw_set_transform_matrix(Transform2D.IDENTITY)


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
	if not (props() and _draw_brush_art(r, down, facing)):
		# Handle leans back from the way it sweeps.
		var top := r.get_center() + Vector2(-facing * r.size.x * 0.9, -r.size.y * 3.2)
		draw_line(r.get_center() + Vector2(0, -r.size.y * 0.4), top, Color("8a6a40"), 4.0)
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, r.size.y * 0.45), Color("6a4a2a"))
		var bristle := Color("d8c48a") if down else Color("a89870")
		for i in 7:
			var x := r.position.x + r.size.x * (i + 0.5) / 7.0
			draw_line(Vector2(x, r.position.y + r.size.y * 0.45), Vector2(x - facing * 3.0 * (1.0 if down else 0.3), r.end.y), bristle, 2.0)
	if game.firebox.brush_blocked and down:
		_text(Vector2(r.position.x - 60, r.position.y - 28), "Too heavy: hold Shift for the hammer", UiTokens.MINIGAME_TEXT_SMALL, Color("ffcf8a"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 120)
	elif game.firebox.brush_jammed and down:
		_text(Vector2(r.position.x - 60, r.position.y - 28), "Too much coal to shove", UiTokens.MINIGAME_TEXT_SMALL, Color("ffcf8a"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 120)
	# Which way it sweeps: Morrie's painted stroke arrow with its sweep end lit, or a drawn arrow.
	var ay := r.position.y - 14.0
	var ax := r.get_center().x
	var guide := SmeltingExtrasArt.tex("smelt_guide_brush_direction") if props() else null
	if guide != null:
		var gw := 44.0
		draw_set_transform(Vector2(ax, ay), 0.0, Vector2(gw / guide.get_width() * facing, gw / guide.get_width()))
		draw_texture(guide, -guide.get_size() * 0.5)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_colored_polygon(PackedVector2Array([Vector2(ax + facing * 26, ay), Vector2(ax + facing * 19, ay - 5), Vector2(ax + facing * 19, ay + 5)]), TEXT)
		return
	draw_line(Vector2(ax - facing * 10, ay), Vector2(ax + facing * 10, ay), TEXT, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(ax + facing * 14, ay), Vector2(ax + facing * 7, ay - 4), Vector2(ax + facing * 7, ay + 4)]), TEXT)


## The brush from its head and handle paintings, joined at the ferrule; the handle leans back from
## the sweep, the head mirrors with it and lifts a little on the way back.
func _draw_brush_art(r: Rect2, down: bool, facing: float) -> bool:
	var head := UiTheme.tex(UiTokens.SMELT_BRUSH_HEAD)
	var handle := UiTheme.tex(UiTokens.SMELT_BRUSH_HANDLE)
	if head == null or handle == null:
		return false
	var hs := head.get_size()
	var w := r.size.x * 1.15
	var h := w * hs.y / hs.x
	var lift := 0.0 if down else r.size.y * 0.5
	var head_rect := Rect2(r.get_center().x - w * 0.5, r.end.y - h - lift, w, h)
	# Handle: from the head's top centre, up and back.
	var ferrule := Vector2(head_rect.get_center().x, head_rect.position.y + h * 0.12)
	var dir := Vector2(-facing * 0.5, -1.0).normalized()
	var length := r.size.y * 3.6 + w * 0.6
	var k := length / handle.get_size().x
	draw_set_transform(ferrule, dir.angle(), Vector2(k, k))
	draw_texture(handle, -UiTokens.SMELT_BRUSH_FERRULE)
	draw_set_transform(head_rect.get_center(), 0.0, Vector2(facing * w / hs.x, h / hs.y))
	draw_texture(head, -hs * 0.5, Color(1, 1, 1) if down else Color(0.85, 0.85, 0.85))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	return true


## The draught: a needle on the chimney showing which way it is pushing the heat right now.
func _draw_draught_dial() -> void:
	var c := chimney_rect()
	var rad := minf(size.y * 0.055, 34.0)
	var centre := Vector2(c.end.x + size.x * 0.05, c.get_center().y + 4)
	var face := UiTheme.tex(UiTokens.SMELT_DIAL_FACE) if props() else null
	if _art != null:
		# Clear of the painted cornice: up and to the right of the chimney cap.
		if face != null:
			rad = minf(size.y * 0.05, 46.0)
		var art := art_rect()
		centre = Vector2(art.end.x - rad - 4.0, art.position.y + rad + 22.0)
	var push := 0.0
	if game.draught_amplitude > 0.0:
		push = clampf(game.draught_push / maxf(game.draught_amplitude * TAU / game.cfg.draught_period_seconds, 0.001), -1.0, 1.0)
	_text(centre + Vector2(-rad - 20, -rad - 8), "Draught", UiTokens.MINIGAME_TEXT_SMALL, TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, rad * 2 + 40)
	if face != null:
		var fs := face.get_size()
		var k := rad * 2.0 / fs.x
		draw_texture_rect(face, Rect2(centre - UiTokens.SMELT_DIAL_CENTRE * k, fs * k), false)
		var needle := UiTheme.tex(UiTokens.SMELT_DIAL_NEEDLE)
		if needle != null and game.draught_amplitude > 0.0:
			# Only the needle turns, about its boss; the length reaches just inside the face.
			var nk := rad * 0.82 / (UiTokens.SMELT_DIAL_PIVOT.y - 6.0)
			draw_set_transform(centre, push * 1.2, Vector2(nk, nk))
			draw_texture(needle, -UiTokens.SMELT_DIAL_PIVOT)
			draw_set_transform_matrix(Transform2D.IDENTITY)
		var cap := UiTheme.tex(UiTokens.SMELT_DIAL_CAP)
		if cap != null:
			var cs := rad * 0.32
			draw_texture_rect(cap, Rect2(centre - Vector2(cs, cs) * 0.5, Vector2(cs, cs)), false)
	else:
		draw_circle(centre, rad, Color("2a2328"))
		draw_arc(centre, rad, 0, TAU, 32, Color("8a8078"), 2.0)
	if game.draught_amplitude <= 0.0:
		_text(centre + Vector2(-rad - 20, rad + 20), "steady", UiTokens.MINIGAME_TEXT_SMALL, TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, rad * 2 + 40)
		return
	# Needle angle follows the draught's push: up = heating, down = cooling.
	var colour := HOT if push > 0.0 else Color("7fb0ff")
	if face == null:
		var tip := centre + Vector2(sin(push * 1.2), -cos(push * 1.2)) * rad * 0.85
		draw_line(centre, tip, colour, 3.0)
		draw_circle(centre, 3.0, TEXT)
	_text(centre + Vector2(-rad - 20, rad + 20), "pushing %s" % ("up" if push > 0.0 else "down"), UiTokens.MINIGAME_TEXT_SMALL, colour, HORIZONTAL_ALIGNMENT_CENTER, rad * 2 + 40)


func _draw_coal() -> void:
	var r := coal_rect()
	var count := game.consumable_count(&"coal")
	# A heap of pieces the size the shovel picks up, filling the pile's area from the bottom; fewer
	# as the pack runs down (every lump showing in practice).
	var k := box_scale()
	var pr := SmeltingFirebox.radius_for((game.cfg.piece_fuel_min + game.cfg.piece_fuel_max) * 0.5, game.cfg.coal_radius_per_lump) * k
	var spots: Array[Vector2] = []
	var row := 0
	while true:
		var y := r.end.y - pr * (1.0 + 1.5 * row)
		var half_w := r.size.x * 0.5 - pr - row * pr * 1.2
		if y < r.position.y + pr * 1.6 or half_w < 0.0:
			break
		var n := int(floor(half_w * 2.0 / (pr * 1.7))) + 1
		for i in n:
			var x := r.get_center().x + (0.0 if n == 1 else lerpf(-half_w, half_w, float(i) / (n - 1)))
			spots.append(Vector2(x, y))
		row += 1
	var show := spots.size() if game.context.practice else mini(spots.size(), ceili(spots.size() * clampf(count / 12.0, 0.0, 1.0)))
	for i in show:
		var c := spots[i]
		var tex := UiTheme.tex(UiTokens.SMELT_COAL[(i * 5 + 3) % UiTokens.SMELT_COAL.size()]) if props() else null
		if tex != null:
			_coal_sprite(tex, c, pr, (fposmod(i * 0.37, 1.0) - 0.5) * 0.8, i % 2 == 0)
		else:
			draw_circle(c, pr, COAL)
			draw_circle(c + Vector2(-pr * 0.3, -pr * 0.3), pr * 0.35, Color("3a383c"))
	if hover == &"coal":
		draw_rect(r, HOVER, false, 2.0)
	var label := "Hold left click here: scoop coal" + (" (practice)" if game.context.practice else " (%d left)" % count)
	_text(Vector2(r.position.x, r.end.y + 22), label, UiTokens.MINIGAME_TEXT, TEXT)


## The controls line under the furnace (Stalker, Dec 15: "Be sure instructions are on screen to hold
## shift to switch to the hammer"). Always drawn while the step runs, on the same line as the coal
## pile's "Hold left click here" label, and always names Shift: what it does changes with what is in
## hand. Sintering shows it too (SinteringView draws through this view).
func bed_hint() -> String:
	if game.hammer.charging:
		return "Shift held: hammer. Let go of left click to swing it down"
	if game.hammer_active():
		return "Shift held: hammer. Hold left click to wind it up, let go to swing"
	if game.shovel != null and not game.shovel.is_empty():
		return "Hold Shift: hammer (tip the shovel out first)"
	return "Hold Shift: hammer     Hold right click: brush"


## Where the controls line is drawn: centred under the fire bed, level with the coal pile's label.
func bed_hint_rect() -> Rect2:
	var fb := firebox_rect()
	var w := maxf(fb.size.x * 1.3, 420.0)
	# Kept on screen on a short stage.
	var y := minf(coal_rect().end.y + 22.0, size.y - 8.0)
	return Rect2(fb.get_center().x - w * 0.5, y - float(UiTokens.MINIGAME_TEXT), w, float(UiTokens.MINIGAME_TEXT) + 6.0)


func _draw_bed_hint() -> void:
	if not game.running:
		return
	var r := bed_hint_rect()
	_text(Vector2(r.position.x, r.end.y - 6.0), bed_hint(), UiTokens.MINIGAME_TEXT, HAMMER_GOLD if game.hammer_active() else TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


## The drawn blade's length on screen: the physics blade's own length (bigger for a better shovel,
## SmeltingShovel.set_size()). The painting is scaled to it, so what is drawn is the blade the coal
## sits on.
func shovel_blade_px() -> float:
	return game.shovel.blade_length * box_scale()


## Draws the shovel painting for blade `sh` with the middle of its floor at `at` (screen) and its
## scoop `blade_px` long. Shared by smelting, sintering and alloying, so every shovel looks and
## faces the same. The painting itself faces left (Stalker, Dec 15 R4: "make sure both shovels face
## the left"), so a left-facing blade draws it as painted: one uniform scale, no mirroring and no
## squash (the old right-facing draw mirrored it and squashed it to 0.55 of its height). Turned about
## the middle of the blade's floor, the tip going down as the tilt grows.
static func draw_shovel_art(ci: CanvasItem, tex: Texture2D, at: Vector2, sh: SmeltingShovel, blade_px: float) -> void:
	var sx := blade_px / (UiTokens.SMELT_SHOVEL_HEEL_X - UiTokens.SMELT_SHOVEL_TIP_X)
	var mid := (UiTokens.SMELT_SHOVEL_TIP_X + UiTokens.SMELT_SHOVEL_HEEL_X) * 0.5
	var left := sh.facing < 0.0
	var sy := sx * (UiTokens.SHOVEL_LEFT_SQUASH if left else UiTokens.SMELT_SHOVEL_SIDE_SQUASH)
	ci.draw_set_transform(at, sh.facing * sh.angle, Vector2(sx if left else -sx, sy))
	ci.draw_texture(tex, -Vector2(mid, UiTokens.SHOVEL_LEFT_FLOOR_Y if left else UiTokens.SMELT_SHOVEL_FLOOR_Y))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## The physics shovel (SmeltingShovel): the blade at its tilt where the simulation has it (a little
## behind the mouse), the coal on it and falling from it, a mark where the mouse holds it, and,
## while it carries coal, a dashed line down from where a tip-out would pour.
func _draw_shovel() -> void:
	var sh := game.shovel
	if sh == null or game.brushing or game.hammer_active():
		return
	var k := box_scale()
	var b := to_screen(sh.pos)
	var blade_px := shovel_blade_px()
	var tex := UiTheme.tex(UiTokens.SMELT_SHOVEL) if props() else null
	if tex != null:
		draw_shovel_art(self, tex, b, sh, blade_px)
	else:
		# Placeholder: the blade's profile and a handle back from the heel.
		var prof := PackedVector2Array()
		for q in sh._profile():
			prof.append(to_screen(sh.to_world(q.x, q.y)))
		var handle_end := to_screen(sh.to_world(-sh.half_length() - sh.blade_length * 1.3, sh.heel_height * 2.0))
		draw_line(prof[0], handle_end, Color("8a6a40"), 5.0)
		draw_polyline(prof, Color("8a8e92"), 4.0)
	# Coal on the blade and coal falling off it.
	for p in sh.pieces:
		var c := to_screen(p.pos)
		var r := p.r * k
		var coal_tex := UiTheme.tex(UiTokens.SMELT_COAL[int(p.look * 60.0) % UiTokens.SMELT_COAL.size()]) if props() else null
		if coal_tex != null:
			_coal_sprite(coal_tex, c, r, (p.look - 0.5) * 0.7, p.look > 0.5)
		else:
			draw_circle(c, r, COAL)
	var loaded := not sh.is_empty()
	if loaded and not sh.tipping():
		var fb := firebox_rect()
		var bx := sh.pour_x()
		var px := to_screen(Vector2(bx, 0)).x
		var top := to_screen(sh.tip()).y
		if px >= fb.position.x and px <= fb.end.x:
			var land := to_screen(Vector2(bx, game.firebox.surface_y(bx))).y
			draw_dashed_line(Vector2(px, top), Vector2(px, maxf(land, top)), UiTokens.SMELT_SHOVEL_POUR, 2.0, 6.0)
	# Where the mouse holds it: the blade follows this a little behind.
	var hand := to_screen(sh.target)
	if hand.distance_to(b) > 6.0:
		draw_arc(hand, 6.0, 0, TAU, 16, UiTokens.SMELT_SHOVEL_HAND, 2.0)
	if loaded or game.scooping:
		var cap := "%.1f / %.1f lumps" % [game.shovel_fuel(), game.shovel_capacity]
		_text(Vector2(b.x - blade_px, b.y + blade_px * 0.5 + 18.0), cap, UiTokens.MINIGAME_TEXT_SMALL, TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, blade_px * 2.0)


## The painted crack overlay registered to this piece's coal base, drawn with the same turn, flip
## and scale as the coal. False when it has no crack yet is not drawn (no art).
func _draw_crack_art(p: SmeltingFirebox.Piece, c: Vector2, r: float) -> bool:
	var stage := crack_stage(game.firebox.damage_share(p))
	if stage == 0:
		return SmeltingExtrasArt.tex("smelt_coal_01_light") != null
	var tex := SmeltingExtrasArt.crack(coal_id(p), stage)
	if tex == null:
		return false
	_coal_sprite(tex, c, r, (p.look - 0.5) * 0.7, p.look > 0.5)
	return true


## Which of the six painted coal bases a piece wears (also picks its registered cracks).
static func coal_id(p: SmeltingFirebox.Piece) -> String:
	return UiTokens.SMELT_COAL[int(p.look * 60.0) % UiTokens.SMELT_COAL.size()]


## How many crack stages a piece shows: 0 whole, then 1, 2 and 3 as its durability drops past
## each third (a piece at 3 is one blow from breaking).
static func crack_stage(damage: float) -> int:
	if damage <= 0.001:
		return 0
	return clampi(ceili(damage * 3.0 - 0.0001), 1, 3)


## Cracks over a damaged piece of coal, stepping up as its durability drops (placeholder art drawn
## in code; each piece cracks along its own lines, from p.look).
func _draw_cracks(p: SmeltingFirebox.Piece, c: Vector2, r: float) -> void:
	var stage := crack_stage(game.firebox.damage_share(p))
	if stage == 0:
		return
	var w := maxf(1.2, r * 0.09)
	for i in stage:
		var a := p.look * TAU + i * 2.2
		var pts := PackedVector2Array([c + Vector2.from_angle(a + PI) * r * 0.15])
		var reach := r * (0.55 + 0.15 * i)
		for k in 3:
			var t := (k + 1) / 3.0
			var bend := sin(p.look * 31.0 + i * 5.0 + k * 2.3) * 0.45
			pts.append(c + Vector2.from_angle(a + bend * (1.0 - t * 0.5)) * reach * t)
		draw_polyline(pts, CRACK, w * 1.8)
		draw_polyline(pts, CRACK_GLOW, w * 0.6)
		if stage == 3 and i == 0:
			# About to go: a branch off the first crack.
			var b0 := pts[2]
			var b1 := b0 + Vector2.from_angle(a + 1.2) * r * 0.4
			draw_line(b0, b1, CRACK, w * 1.5)
			draw_line(b0, b1, CRACK_GLOW, w * 0.5)


## How the coal hammer is drawn: straight up and straight down onto the aim (Stalker, Dec 15: no
## left-right motion; the hammer comes down exactly where it is aimed). Pressing and assembly keep
## the shared arc over the shoulder.
func hammer_draw_opts() -> Dictionary:
	var opts := {"straight": true}
	if game.hammer.swinging:
		opts["trail"] = CraftHammerView.swing_start_pose(game.hammer)
	return opts


## The coal hammer over the bed while it is in hand (Shift held with an empty shovel) or swinging:
## the shared drawn hammer (CraftHammerView) with its face on the coal it would land on, pulled
## back with the wind-up, a ring round the piece under the head with its durability, and the
## wind-up meter beside it.
func _draw_hammer() -> void:
	if not game.hammer_active():
		return
	var h := game.hammer
	if not h.busy() and hover != &"firebox":
		return
	var box := game.firebox
	var point: Vector2
	if h.busy():
		point = game.hammer_point()
	else:
		point = box.strike_point(clampf(to_box(pointer).x, 0.0, box.width))
	var k := box_scale()
	var c := to_screen(point)
	var cfg := game.cfg
	var under := box.piece_under(point, cfg.hammer_head_radius)
	if under != null and box.breakable(under):
		var pc := to_screen(under.pos)
		var pr := under.r * k
		# The painted aim ring round the piece under the head (the drawn ring without it).
		var ring := SmeltingExtrasArt.tex("smelt_guide_aim_ring") if props() else null
		if ring != null:
			var rs := (pr + 6.0) * 2.2
			draw_texture_rect(ring, Rect2(pc - Vector2(rs, rs) * 0.5, Vector2(rs, rs)), false, Color(1, 1, 1, 0.8))
		else:
			draw_arc(pc, pr + 3.0, 0.0, TAU, 28, Color(1, 1, 1, 0.55), 1.5)
		# Its durability: a short bar under it, shrinking with every blow.
		var left := clampf(under.durability / maxf(under.durability_max, 0.0001), 0.0, 1.0)
		var bar := Rect2(pc.x - pr, pc.y + pr + 5.0, pr * 2.0, 4.0)
		draw_rect(bar, Color(0.05, 0.05, 0.06, 0.85))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, bar.size.y)), Color("c86a2a").lerp(HAMMER_GOLD, left))
	elif under != null:
		_text(Vector2(c.x - 70.0, c.y + 22.0), "too small to break", UiTokens.MINIGAME_TEXT_SMALL, TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 140.0)
	var pose := CraftHammerView.pose_for(h)
	CraftHammerView.draw(self, c, pose, cfg.hammer_length * k, hammer_draw_opts())
	if h.charging:
		# The wind-up meter: fills as the hammer comes back, gold once a blow is full. Holding
		# longer costs nothing.
		var m := Rect2(c.x - cfg.hammer_length * k * 0.5 - 18.0, c.y - 76.0, 12.0, 70.0)
		draw_rect(m, Color(0.05, 0.05, 0.06, 0.9))
		var v := h.charge
		var power := h.power_share(v)
		var col := HAMMER_GOLD if h.in_sweet() else TEXT_DIM.lerp(TEXT, power)
		draw_rect(Rect2(m.position.x, m.end.y - v * m.size.y, m.size.x, v * m.size.y), Color(col, 0.85))
		draw_rect(m, TEXT_DIM, false, 1.0)
		_text(Vector2(m.get_center().x - 66.0, m.position.y - 6.0), "FULL" if h.in_sweet() else "power %d%%" % roundi(power * 100.0), UiTokens.MINIGAME_TEXT_SMALL, HAMMER_GOLD if h.in_sweet() else TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 132.0)


## The heat gauge frame (nine-sliced so its caps keep their shape) around `r`, the strip's rect.
## Returns how far the frame reaches left and right of the strip.
func _draw_gauge_frame(r: Rect2) -> Vector2:
	var frame := UiTheme.tex(UiTokens.SMELT_HEAT_FRAME) if props() else null
	if frame == null:
		draw_rect(r.grow(3), Color("2a2328"))
		return Vector2(3, 3)
	var slot := UiTokens.SMELT_HEAT_SLOT
	var fs := frame.get_size()
	var s := r.size.x / slot.size.x
	var sb := StyleBoxTexture.new()
	sb.texture = frame
	sb.texture_margin_left = slot.position.x
	sb.texture_margin_top = slot.position.y
	sb.texture_margin_right = fs.x - slot.end.x
	sb.texture_margin_bottom = fs.y - slot.end.y
	var outer := Rect2(r.position / s - slot.position, r.size / s + fs - slot.size)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
	draw_style_box(sb, outer)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	return Vector2(slot.position.x, fs.x - slot.end.x) * s


func _draw_thermometer() -> void:
	var r := thermo_rect()
	var edge := _draw_gauge_frame(r)
	# Coloured zones: cold, band, ideal (gold), too hot.
	var y_min := temp_to_y(game.band_min)
	var y_max := temp_to_y(game.band_max)
	var y_i0 := temp_to_y(game.ideal - game.ideal_half)
	var y_i1 := temp_to_y(game.ideal + game.ideal_half)
	var strip := UiTheme.tex(UiTokens.SMELT_HEAT_STRIP) if props() else null
	var zones := [
		[y_min, r.end.y, COLD], [y_max, y_min, BAND.darkened(0.25)], [y_i1, y_i0, Color("e8b923")],
		[r.position.y, y_max, HOT.darkened(0.3)]]
	for z: Array in zones:
		var zr := Rect2(r.position.x, z[0], r.size.x, z[1] - z[0])
		if zr.size.y <= 0.0:
			continue
		draw_rect(zr, z[2])
		if strip != null:
			# The grayscale strip's wash over each zone (bounds stay live, from the material).
			var ss := strip.get_size()
			var src := Rect2(0, (zr.position.y - r.position.y) / r.size.y * ss.y, ss.x, zr.size.y / r.size.y * ss.y)
			draw_texture_rect_region(strip, zr, src, Color(Color(z[2]).lightened(0.45), 0.5))
	for t in [game.band_min, game.ideal, game.band_max, display_max()]:
		var y := temp_to_y(t)
		draw_line(Vector2(r.position.x - 6, y), Vector2(r.position.x, y), TEXT_DIM, 1.0)
		_text(Vector2(r.position.x - edge.x - 52, y + 6), str(roundi(t)), UiTokens.MINIGAME_TEXT_SMALL, TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 46)
	var label_x := r.end.x + maxf(edge.y + 6.0, 56.0 if props() else 0.0)
	_text(Vector2(label_x, (y_i0 + y_i1) * 0.5 + 6), "ideal", UiTokens.MINIGAME_TEXT_SMALL, Color("e8b923"))
	_text(Vector2(label_x, y_max - 4), "burns", UiTokens.MINIGAME_TEXT_SMALL, HOT)
	# Hollow marker: where the heat already on its way (and the draught) will take the furnace.
	# Worse bellows deliver their heat later, so this runs further ahead of the real marker.
	var ahead := game.forecast(game.heat_arrival)
	var y_ahead := temp_to_y(ahead)
	var ahead_pts := PackedVector2Array([Vector2(r.position.x - 2, y_ahead), Vector2(r.position.x - 16, y_ahead - 8), Vector2(r.position.x - 16, y_ahead + 8), Vector2(r.position.x - 2, y_ahead)])
	draw_polyline(ahead_pts, Color(1, 1, 1, 0.85), 2.0)
	# Current temperature marker.
	var y := temp_to_y(game.temperature)
	var colour := TEXT
	if game.temperature > game.band_max:
		colour = HOT
	elif game.in_ideal():
		colour = Color("ffe680")
	draw_line(Vector2(r.position.x - 4, y), Vector2(r.end.x + 2, y), colour, 3.0)
	var pointer_tex := UiTheme.tex(UiTokens.SMELT_HEAT_POINTER) if props() else null
	if pointer_tex != null:
		var ps := pointer_tex.get_size()
		var pk := 30.0 / ps.y
		draw_texture_rect(pointer_tex, Rect2(Vector2(r.end.x - 4, y - ps.y * pk * 0.5), ps * pk), false)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(r.end.x + 2, y), Vector2(r.end.x + 16, y - 8), Vector2(r.end.x + 16, y + 8)]), colour)
	var readout_y := r.end.y + (70.0 if props() else 22.0)
	_text(Vector2(r.position.x - 40, readout_y), "%d°" % roundi(game.temperature), UiTokens.MINIGAME_TEXT + 4, colour, HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 80)
	# Draught arrow beside the marker: which way, and how hard, it is pushing.
	if game.draught_amplitude > 0.0:
		var push := game.draught_push
		var len := clampf(push * 2.0, -40.0, 40.0)
		if absf(len) > 2.0:
			var ax := label_x + 62.0 if pointer_tex != null else r.end.x + 26.0
			var arrow_colour := HOT if push > 0.0 else Color("7fb0ff")
			var trend := UiTheme.tex(UiTokens.SMELT_HEAT_TREND_UP if push > 0.0 else UiTokens.SMELT_HEAT_TREND_DOWN) if props() else null
			if trend != null:
				var th := 18.0 + absf(len) * 0.5
				var tw := th * trend.get_size().x / trend.get_size().y
				var ty := y - th - 18.0 if push > 0.0 else y + 18.0
				draw_texture_rect(trend, Rect2(ax - tw * 0.5, ty, tw, th), false, Color(1, 1, 1).lerp(arrow_colour, 0.35))
			else:
				draw_line(Vector2(ax, y), Vector2(ax, y - len), arrow_colour, 3.0)
				var head := y - len
				var dir := -signf(len)
				draw_colored_polygon(PackedVector2Array([Vector2(ax - 6, head), Vector2(ax + 6, head), Vector2(ax, head + dir * 8.0)]), arrow_colour)


const BAR_STEP := 54.0


func _bar(pos: Vector2, w: float, label: String, value: float, colour: Color, right_text: String, flash := false) -> float:
	_text(pos + Vector2(0, 18), label, UiTokens.MINIGAME_TEXT, TEXT)
	var bar := Rect2(pos + Vector2(0, 26), Vector2(w, 16))
	draw_rect(bar, UiTokens.MINIGAME_TRACK)
	var c := colour
	if flash and fposmod(game.elapsed(), 0.5) < 0.25:
		c = c.lightened(0.5)
	draw_rect(Rect2(bar.position, Vector2(w * clampf(value, 0.0, 1.0), bar.size.y)), c)
	draw_rect(bar, Color(UiTokens.GOLD, 0.35), false, 1.0)
	_text(Vector2(pos.x, pos.y + 18), right_text, UiTokens.MINIGAME_TEXT_SMALL, TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, w)
	return BAR_STEP


## Fire balance: where the heat sits across the bed, with the safe zone marked.
func _balance_bar(pos: Vector2, w: float) -> float:
	_text(pos + Vector2(0, 18), "Fire balance", UiTokens.MINIGAME_TEXT, TEXT)
	var bar := Rect2(pos + Vector2(0, 26), Vector2(w, 16))
	draw_rect(bar, UiTokens.MINIGAME_TRACK)
	var lim := game.cfg.balance_limit
	var safe := Rect2(bar.position.x + bar.size.x * (0.5 - lim * 0.5), bar.position.y, bar.size.x * lim, bar.size.y)
	draw_rect(safe, Color("3f5a3a"))
	var mx := bar.position.x + bar.size.x * (0.5 + 0.5 * clampf(game.balance, -1.0, 1.0))
	draw_rect(Rect2(mx - 3, bar.position.y - 2, 6, bar.size.y + 4), HOT if game.lopsided() else TEXT)
	draw_rect(bar, Color(UiTokens.GOLD, 0.35), false, 1.0)
	var side := "even" if absf(game.balance) < 0.08 else ("left" if game.balance < 0.0 else "right")
	_text(Vector2(pos.x, pos.y + 18), side, UiTokens.MINIGAME_TEXT_SMALL, TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, w)
	return BAR_STEP


func _draw_panel() -> void:
	var p := panel_rect()
	var frame := UiTheme.build().get_stylebox("panel", "HudFrame") if props() else null
	if frame != null:
		draw_style_box(frame, p)
	else:
		draw_rect(p, UiTokens.MINIGAME_PANEL)
	var pad := float(UiTokens.SPACE_XL)
	var x := p.position.x + pad
	var w := p.size.x - pad * 2.0
	var y := p.position.y + pad * 0.75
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
		y += _bar(Vector2(x, y), w, "Working stamina", st.current / cap, UiTokens.STAMINA,
				"free (practice)" if game.context.practice else "%d / %d" % [roundi(st.current), roundi(cap)])
	y += 8
	var par := game.context.par_seconds
	_text(Vector2(x, y + 18), "Time %.1f s  (par %d s)" % [game.elapsed(), roundi(par)], UiTokens.MINIGAME_TEXT, TEXT)
	y += 26
	_text(Vector2(x, y + 18), "Speed so far: %d%%" % roundi(game.speed_score_now() * 100.0), UiTokens.MINIGAME_TEXT_SMALL, TEXT_DIM)
	y += 22
	var prec := game.precision_now() if game.reached_band else 0.0
	_text(Vector2(x, y + 18), "Heat control so far: %s" % ("%d%%" % roundi(prec * 100.0) if game.reached_band else "starts at %d°" % roundi(game.band_min)), UiTokens.MINIGAME_TEXT_SMALL, TEXT_DIM)
	y += 22
	if game.reached_band:
		var share := 100.0 * game.ideal_seconds / maxf(game.measured_seconds, 0.001)
		_text(Vector2(x, y + 18), "In the ideal zone: %d%%" % roundi(share), UiTokens.MINIGAME_TEXT_SMALL, TEXT_DIM)
	y += 30
	var tips := [
		"Keep the marker in the gold zone.",
		"Hold left click on the coal to fill the shovel.",
		"Carry it calmly; click over the bed to tip it.",
		"Hold right click to brush away ash.",
		"Hold Shift: hammer. Left click winds, let go swings.",
		"Keep the coal even across the bed.",
		"Mouse wheel tilts the blade a little.",
	]
	for tip in tips:
		if y + 22 > p.end.y - pad * 0.5:
			break
		_text(Vector2(x, y + 18), tip, UiTokens.MINIGAME_TEXT_SMALL, TEXT_DIM)
		y += 22
	if not game.running and game.result != null:
		y += 10
		var text := "Melt complete." if not game.result.failed else game.result.fail_text
		_text(Vector2(x, y + 18), text, UiTokens.MINIGAME_TEXT, Color("ffcf8a") if game.result.failed else Color("ffe680"), HORIZONTAL_ALIGNMENT_LEFT, w)
