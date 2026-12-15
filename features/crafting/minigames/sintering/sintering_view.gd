class_name SinteringView
extends SmeltingView
## Placeholder art for sintering: smelting's furnace, bellows, fire bed, thermometer and panel,
## with the crucible swapped for a tray of compacts that glow and shrink as they soak (and sag
## when they overheat), and the panel's words changed from melting to sintering.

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


## A refractory tray holding the compacts, in place of the crucible.
func _draw_crucible(chamber: Rect2, glow: Color) -> void:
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
