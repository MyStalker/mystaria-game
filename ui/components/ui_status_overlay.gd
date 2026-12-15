class_name UiStatusOverlay
extends Control
## Status buildup laid over a health bar: one translucent bar per status in that status's colour
## (frost light blue), filled to buildup / advanced threshold, with a thin mark where standard
## severity starts, and the status icons at the right end of the bar. Advanced severity pulses
## (steady with reduced effects). Several statuses share the bar as equal horizontal stripes, in
## catalogue order (provisional until the stacking rule is specified). describe() gives the text
## equivalent for tooltips.
## Add as a full-rect child of the health bar and set `statuses`. Shared by the HUD health bar (the
## slim v05 vitals set `inset`, `band` and `icons`); the world-space bars use draw_on() with the
## same look.

## Inset of the bar interior from the control rect (the painted bar's 2 px rim scaled to 26 px).
const INSET := Vector2(4, 4)
const BAR_ALPHA := 0.6
const ICON_GAP := 2.0

## Inset of the bar interior (INSET for the old 26 px bar; the slim v05 vitals use less).
var inset := INSET:
	set(v):
		inset = v
		queue_redraw()
## Draw the status icons at the bar's right end (the v05 vitals show them on the portrait instead).
var icons := true:
	set(v):
		icons = v
		queue_redraw()
## Share of the interior's height the stripes take, from the bottom (v05 slim bars: a band along
## the bottom edge so the health colour above it stays readable).
var band := 1.0:
	set(v):
		band = clampf(v, 0.05, 1.0)
		queue_redraw()

var statuses: StatusSet:
	set(v):
		if statuses != null and statuses.changed.is_connected(queue_redraw):
			statuses.changed.disconnect(queue_redraw)
		statuses = v
		if statuses != null:
			statuses.changed.connect(queue_redraw)
		queue_redraw()

var _t := 0.0


func _init() -> void:
	name = "StatusOverlay"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_t += delta
	if statuses != null and not statuses.is_empty():
		queue_redraw()


func _draw() -> void:
	if statuses == null:
		return
	var inner := Rect2(inset, size - inset * 2.0)
	var h := inner.size.y * band
	draw_on(self, Rect2(inner.position.x, inner.end.y - h, inner.size.x, h), statuses.entries(), _t, icons)


## Draws the status bars (and optionally icons) over `bar_rect` on any CanvasItem.
static func draw_on(ci: CanvasItem, bar_rect: Rect2, entries: Array[Dictionary], t: float, icons: bool, icon_size: float = -1.0) -> void:
	var shown := entries.filter(func(e: Dictionary) -> bool: return e.buildup > 0)
	if shown.is_empty():
		return
	var n := shown.size()
	var stripe := bar_rect.size.y / n
	for i in n:
		var e: Dictionary = shown[i]
		var c: Color = e.color
		var alpha := stripe_alpha(e.severity, t)
		var r := Rect2(bar_rect.position + Vector2(0, stripe * i), Vector2(bar_rect.size.x * float(e.fraction), stripe))
		ci.draw_rect(r, Color(c, alpha))
		# Standard severity mark.
		var mx := bar_rect.position.x + bar_rect.size.x * float(e.standard_fraction)
		ci.draw_line(Vector2(mx, r.position.y), Vector2(mx, r.end.y), Color(c.lightened(0.5), 0.9), maxf(1.0, stripe * 0.12))
	if not icons:
		return
	var s := icon_size if icon_size > 0.0 else bar_rect.size.y + INSET.y * 2.0 - 2.0
	var x := bar_rect.end.x - s
	for i in range(n - 1, -1, -1):
		var e: Dictionary = shown[i]
		draw_icon(ci, Rect2(Vector2(x, bar_rect.get_center().y - s / 2.0), Vector2(s, s)), e)
		x -= s + ICON_GAP


## Width the status icons take at the right end of a bar `bar_height` tall (0 with no buildup), so
## the bar's live number can stay clear of them.
static func icons_width(entries: Array[Dictionary], bar_height: float) -> float:
	var n := entries.filter(func(e: Dictionary) -> bool: return e.buildup > 0).size()
	if n == 0:
		return 0.0
	var s := bar_height - 2.0
	return n * s + (n - 1) * ICON_GAP + INSET.x


## Opacity of a buildup stripe at time `t`. Advanced severity pulses; with reduced effects it
## holds steady at the pulse's peak.
static func stripe_alpha(severity: int, t: float) -> float:
	if severity != StatusSet.Severity.ADVANCED:
		return BAR_ALPHA
	if AccessibilitySettings.reduced_effects():
		return 0.7
	return 0.45 + 0.25 * (0.5 + 0.5 * sin(t * 5.0))


## One status icon; a coloured ring marks standard (thin) or advanced (thick) severity. Without art,
## a coloured disc stands in.
static func draw_icon(ci: CanvasItem, r: Rect2, e: Dictionary) -> void:
	var tex := StatusCatalog.icon_texture(e.id)
	var c: Color = e.color
	var centre := r.get_center()
	var rad := r.size.x * 0.5
	ci.draw_circle(centre, rad, Color(0.05, 0.08, 0.12, 0.7))
	if e.severity != StatusSet.Severity.NONE:
		ci.draw_arc(centre, rad - 0.5, 0, TAU, 24, c, 1.0 if e.severity == StatusSet.Severity.STANDARD else 2.0, true)
	if tex != null:
		ci.draw_texture_rect(tex, r.grow(-r.size.x * 0.1), false)
	else:
		# Placeholder (no approved art yet: incapacitated, Shimmer Guard, Shimmerbreak): a flat
		# disc in the status colour with a short text label, so it never reads by colour alone.
		ci.draw_circle(centre, rad * 0.62, c)
		var font := UiTheme.ui_font(UiTheme.WGHT_BOLD)
		var fs := maxi(8, int(r.size.y * 0.42))
		var label := short_label(e.get("name", String(e.get("id", ""))))
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var base := Vector2(centre.x - w * 0.5, centre.y + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5)
		ci.draw_string_outline(font, base, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0, 0, 0.85))
		ci.draw_string(font, base, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTokens.IVORY)


## Two-letter label for a placeholder status icon: initials of a two-word name ("Shimmer Guard"
## -> "SG"), else the name's first two letters ("Incapacitated" -> "In").
static func short_label(status_name: String) -> String:
	var words := status_name.split(" ", false)
	if words.size() >= 2:
		return (words[0].left(1) + words[1].left(1)).to_upper()
	return status_name.left(2)


## Text equivalent of the overlay for tooltips and accessibility: one line per status with its
## severity and buildup ("Frost: standard (buildup 45)").
static func describe(entries: Array[Dictionary]) -> String:
	var lines := PackedStringArray()
	for e: Dictionary in entries:
		if e.buildup <= 0:
			continue
		var sev := "building"
		if e.severity == StatusSet.Severity.STANDARD:
			sev = "standard"
		elif e.severity == StatusSet.Severity.ADVANCED:
			sev = "advanced"
		lines.append("%s: %s (buildup %d)" % [e.name, sev, e.buildup])
	return "\n".join(lines)
