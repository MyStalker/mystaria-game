class_name SinteringView
extends SmeltingView
## Sintering's picture: smelting's furnace, bellows, fire bed, thermometer and panel (the shared,
## already approved smelter), with the crucible swapped for a tray of compacts that glow and
## shrink as they soak (and sag when they overheat), and the panel's words changed from melting
## to sintering. With Morrie's painted tray and compact states (SinteringArt) the tray is drawn
## from them; without them, the old shapes. The art only reads the simulation: soak, heat and the
## slump meter choose and blend the states, nothing here changes them.

const RELABEL := {
	"Melt": "Soak",
	"Burn meter": "Slump meter",
	"Melt complete.": "Sintered: drawn out with the tongs.",
	"Keep the marker in the gold zone.": "Keep the marker in the gold zone to soak.",
	"burns": "slumps",
}


func _text(pos: Vector2, s: String, font_size: int = 15, colour: Color = TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	super._text(pos, RELABEL.get(s, s), font_size, colour, align, width)


func _bar(pos: Vector2, w: float, label: String, value: float, colour: Color, right_text: String, flash := false) -> float:
	return super._bar(pos, w, RELABEL.get(label, label), value, colour, right_text, flash)


func _draw_title() -> void:
	var ctx := game.context
	var name := ctx.recipe.display_name if ctx.recipe else "Sintering"
	_text(Vector2(size.x * 0.02, 26), "Sintering: %s" % name, 20)
	var kit: Array[String] = []
	for role: StringName in [&"furnace", &"bellows", &"tongs"]:
		if ctx.implements.has(role):
			kit.append(ctx.implement(role).describe())
	_text(Vector2(size.x * 0.02, 46), "  ".join(kit), 13, TEXT_DIM)


## Sintering heats compacts on a tray, not metal in a crucible, so the painted crucible is
## never shown here; _draw_crucible() below draws the tray (placeholder until Morrie's art).
func _draw_crucible_art(_chamber: Rect2, _glow: Color) -> bool:
	return false


## A refractory tray holding the compacts, in place of the crucible: painted when the art is in
## the project (and the painted furnace is up), the old shapes otherwise.
func _draw_crucible(chamber: Rect2, glow: Color) -> void:
	if props() and SinteringArt.available():
		_draw_tray_art(chamber, glow)
	else:
		_draw_tray_shapes(chamber, glow)


## Where the painted tray sits in the chamber: on its floor, centred, most of its width.
func tray_rect(chamber: Rect2) -> Rect2:
	var tray := SinteringArt.tex(SinteringArt.TRAY)
	var w := chamber.size.x * 0.84
	var h := w * tray.get_size().y / tray.get_size().x
	return Rect2(chamber.get_center().x - w * 0.5, chamber.end.y - 2.0 - h, w, h)


## How far each compact state shows, from the simulation (0 to 1 each):
##   finished  the soak bar: the pressed cake turns into the sintered aggregate as it soaks
##   soaking   the heat: the compacts glow over the last 250 degrees up to the band (while it runs)
##   slumped   the slump meter (time above the band), as before
## and the soak shrink (12 % at a full soak, as the old drawing).
func compact_states() -> Dictionary:
	var soak := clampf(game.melt, 0.0, 1.0)
	var hot := clampf(inverse_lerp(game.band_min - 250.0, game.band_min, game.temperature), 0.0, 1.0)
	return {
		"finished": smoothstep(0.35, 1.0, soak),
		"soaking": hot * 0.9 if game.running else 0.0,
		"slumped": clampf(game.burn_seconds / maxf(game.cfg.burn_seconds_to_fail, 0.01), 0.0, 1.0),
		"shrink": 1.0 - 0.12 * soak,
	}


func _draw_tray_art(chamber: Rect2, glow: Color) -> void:
	var sg := game as SinteringMinigame
	var n := maxi(sg.compacts if sg else 2, 1)
	var tray := SinteringArt.tex(SinteringArt.TRAY)
	var tr := tray_rect(chamber)
	var lit := _art.modulate_at(SmeltingFurnaceArt.UPPER.get_center())
	var st := compact_states()
	var seat := tr.position.y + tr.size.y * SinteringArt.TRAY_SEAT
	var slot := tr.size.x * 0.92 / n
	var k := minf(slot * 0.88, tr.size.x * 0.42) / SinteringArt.COMPACT_WIDTH * float(st.shrink)
	# Slumping squashes a little on top of the painted sag (the old drawing's overheat sag).
	var squash := 1.0 - 0.15 * float(st.slumped)
	var layers := [
		[SinteringArt.PRESSED, 1.0, lit],
		[SinteringArt.FINISHED, float(st.finished), lit],
		[SinteringArt.SLUMPED, float(st.slumped), lit],
		# The hot state carries its own light: not darkened by the chamber, no halo beyond it.
		# It fades as the soak finishes and as the compacts slump, so those states read through it.
		[SinteringArt.SOAKING, float(st.soaking) * (1.0 - 0.6 * float(st.finished)) * (1.0 - 0.7 * float(st.slumped)), Color.WHITE],
	]
	draw_texture_rect(tray, tr, false, lit)
	for i in n:
		var foot := Vector2(tr.position.x + tr.size.x * 0.04 + slot * (i + 0.5), seat)
		for layer: Array in layers:
			var a: float = layer[1]
			if a <= 0.01:
				continue
			var t := SinteringArt.tex(layer[0])
			var sz := t.get_size() * k
			sz.y *= squash
			var r := Rect2(foot.x - sz.x * 0.5, foot.y - sz.y + SinteringArt.COMPACT_FOOT * k, sz.x, sz.y)
			var c: Color = layer[2]
			draw_texture_rect(t, r, false, Color(c.r, c.g, c.b, a))
	# The side the fire is piled under glows hotter; red when it is lopsided enough to crack
	# (a cue drawn over the tray, never painted into it).
	var b := game.balance
	var glow_tex := UiTheme.tex(UiTokens.SMELT_FX_GLOW)
	if absf(b) > 0.05 and glow_tex != null:
		var side := 1.0 if b > 0.0 else -1.0
		var a := clampf(absf(b) / maxf(game.cfg.balance_limit, 0.01), 0.0, 1.0) * 0.7
		var gs := Vector2(tr.size.x * 0.6, tr.size.y * 3.0)
		var gc := Vector2(tr.get_center().x + tr.size.x * 0.3 * side, tr.position.y)
		draw_texture_rect(glow_tex, Rect2(gc - gs * 0.5, gs), false, Color(HOT if game.lopsided() else glow, a))
	if game.lopsided():
		_text(Vector2(chamber.position.x, tr.position.y - chamber.size.y * 0.42), "Uneven heat!", 14, HOT, HORIZONTAL_ALIGNMENT_CENTER, chamber.size.x)


## The old all-shapes tray (no art).
func _draw_tray_shapes(chamber: Rect2, glow: Color) -> void:
	var sg := game as SinteringMinigame
	var n := maxi(sg.compacts if sg else 2, 1)
	var cx := chamber.get_center().x
	var bot := chamber.end.y - 6.0
	var tray_w := chamber.size.x * 0.6
	var tray := Rect2(cx - tray_w * 0.5, bot - 14.0, tray_w, 14.0)
	draw_rect(tray, Color("6a5a4c"))
	draw_rect(tray, Color("2d2622"), false, 2.0)
	var soak := game.melt
	var heat := clampf(inverse_lerp(game.cfg.display_min_temperature, game.band_max, game.temperature), 0.0, 1.0)
	var sag := clampf(game.burn_seconds / maxf(game.cfg.burn_seconds_to_fail, 0.01), 0.0, 1.0)
	var gap := 8.0
	var w := (tray_w - gap * (n + 1)) / n
	for i in n:
		# Compacts shrink a little as they sinter, and sag when they overheat.
		var shrink := 1.0 - 0.12 * soak
		var bw := w * shrink
		var bh := minf(w * 0.55, chamber.size.y * 0.25) * shrink * (1.0 - 0.45 * sag)
		var x := tray.position.x + gap + i * (w + gap) + (w - bw) * 0.5
		var r := Rect2(x, tray.position.y - bh, bw, bh)
		var body := Color("8a8f9c").lerp(glow, heat * 0.8)
		if sag > 0.0:
			var pts := PackedVector2Array([r.position + Vector2(0, bh * 0.2 * sag), Vector2(r.end.x, r.position.y + bh * 0.2 * sag),
				Vector2(r.end.x + 3.0 * sag, r.end.y), Vector2(r.position.x - 3.0 * sag, r.end.y)])
			draw_colored_polygon(pts, body)
		else:
			draw_rect(r, body)
		draw_rect(r, Color("3a3f4a"), false, 1.5)
	var b := game.balance
	if absf(b) > 0.05:
		var side := 1.0 if b > 0.0 else -1.0
		var a := clampf(absf(b) / maxf(game.cfg.balance_limit, 0.01), 0.0, 1.0) * 0.6
		var edge := Rect2(cx + (0.0 if side > 0.0 else -tray_w * 0.5), tray.position.y, tray_w * 0.5, tray.size.y)
		draw_rect(edge, Color(HOT if game.lopsided() else glow, a))
	if game.lopsided():
		_text(Vector2(chamber.position.x, tray.position.y - chamber.size.y * 0.3), "Uneven heat!", 14, HOT, HORIZONTAL_ALIGNMENT_CENTER, chamber.size.x)
