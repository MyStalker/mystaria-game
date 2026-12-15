class_name UiStatusOverlay
extends Control
## Status buildup laid over a health bar: one translucent bar per status in that status's colour
## (frost light blue), filled to buildup / advanced threshold, with a thin mark where standard
## severity starts, and the status icons at the right end of the bar. Advanced severity pulses.
## Add as a full-rect child of the health bar and set `statuses`. Shared by the HUD health bar; the
## world-space enemy bar uses draw_on() with the same look.

## Inset of the bar interior from the control rect (the painted bar's 2 px rim scaled to 26 px).
const INSET := Vector2(4, 4)
const BAR_ALPHA := 0.6
const ICON_GAP := 2.0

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
	var inner := Rect2(INSET, size - INSET * 2.0)
	draw_on(self, inner, statuses.entries(), _t, true)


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
		var alpha := BAR_ALPHA
		if e.severity == StatusSet.Severity.ADVANCED:
			alpha = 0.45 + 0.25 * (0.5 + 0.5 * sin(t * 5.0))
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
		ci.draw_circle(centre, rad * 0.55, c)
