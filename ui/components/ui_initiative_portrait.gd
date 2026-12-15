class_name UiInitiativePortrait
extends BaseButton
## One initiative portrait (combat UI pack 1.1), drawn bottom to top:
## dark backing (keeps the ivory question-mark placeholder legible on both factions) → character
## portrait (portrait_<id>, question-mark placeholders until final art; `portrait_texture` overrides
## it, used for Rascal's approved v05 crop) → injury fill (v05: red rising from the bottom of the
## aperture as HP is lost, falling as it returns) → status buildup strips (v05: a hatched strip per
## status at the aperture's right edge, beside the injury boundary, never replacing it) → faction
## frame (ui_portrait_frame_party / _enemy; different silhouettes, not colour alone) → gold
## current-turn overlay → status icon in the top-right corner → state badge in the bottom-right
## corner. The name stays live text under it.
##
## The portrait canvas, aperture, anchor and hit region are laid out on a fixed 72x72 canvas, so
## final art can be swapped in by replacing the PNG with the same id; nothing here changes. A
## larger custom_minimum_size (the top-left vitals portrait) draws the same canvas scaled.

const SIZE := Vector2(72, 72)
const BADGE := Vector2(24, 24)
## Inner aperture of both frames (measured on the 72x72 canvas): the backing fills it.
const APERTURE := Rect2(12, 12, 48, 48)
const STATE_BADGES := {
	Combatant.State.INCAPACITATED: "ui_badge_state_incapacitated",
	Combatant.State.DEAD: "ui_badge_state_dead",
	Combatant.State.KNOCKED_OUT: "ui_badge_state_knocked_out",
	Combatant.State.CAPTURED: "ui_badge_state_captured",
}
## Rascal's approved v05 portrait crop (unframed, the approved smirk), drawn into the aperture.
const RASCAL_CROP := "res://assets/ui/hud_v05/portraits/rascal_hud_crop.png"
## Width of one status strip and the size of the corner status icon (72 canvas).
const STATUS_STRIP_W := 6.0
const STATUS_ICON := 18.0

var portrait_id := "":
	set(v):
		portrait_id = v
		queue_redraw()
## Overrides the portrait_<id> art when set (Rascal's v05 crop).
var portrait_texture: Texture2D:
	set(v):
		portrait_texture = v
		queue_redraw()
var party := true:
	set(v):
		party = v
		queue_redraw()
var current := false:
	set(v):
		if current != v:
			current = v
			queue_redraw()
## Combatant.State, or -1 for none.
var badge_state := -1:
	set(v):
		if badge_state != v:
			badge_state = v
			queue_redraw()
## Share of HP lost, 0 (unhurt) to 1: the red rising from the bottom of the aperture.
var injury := 0.0:
	set(v):
		v = clampf(v, 0.0, 1.0)
		if not is_equal_approx(v, injury):
			injury = v
			queue_redraw()
## While the Shimmer Guard is active the injury fill is Shimmer purple (Shimmer lost) instead.
var injury_shimmer := false:
	set(v):
		if v != injury_shimmer:
			injury_shimmer = v
			queue_redraw()
## Status buildup (frost...) drawn as strips beside the injury fill, never over it.
var statuses: StatusSet:
	set(v):
		statuses = v
		queue_redraw()

var _t := 0.0
static var _crop: Texture2D


func _init() -> void:
	custom_minimum_size = SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _process(delta: float) -> void:
	_t += delta
	if statuses != null and not statuses.is_empty():
		queue_redraw()


## Rascal's v05 crop, resampled once (Lanczos, with mipmaps) so the 398 px painting stays smooth in
## the 48 to 64 px aperture. Null if the file is missing.
static func rascal_crop() -> Texture2D:
	if _crop != null:
		return _crop
	if not ResourceLoader.exists(RASCAL_CROP):
		return null
	var src: Texture2D = load(RASCAL_CROP)
	var img := src.get_image()
	if img == null:
		_crop = src
		return _crop
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	_crop = ImageTexture.create_from_image(img)
	return _crop


## The badge texture id showing now ("" for none).
func badge_id() -> String:
	return STATE_BADGES.get(badge_state, "")


## The injury fill's rect on the 72x72 canvas (zero height when unhurt). For tests.
func injury_rect() -> Rect2:
	var h := APERTURE.size.y * injury
	return Rect2(APERTURE.position.x, APERTURE.end.y - h, APERTURE.size.x, h)


## Status entries with buildup, in catalogue order (strip 0 hugs the right edge).
func shown_statuses() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if statuses == null:
		return out
	for e: Dictionary in statuses.entries():
		if e.buildup > 0:
			out.append(e)
	return out


## Rect of status strip `i` on the 72x72 canvas: at the aperture's right edge, rising from the
## bottom to the buildup's share of the advanced threshold. For tests.
func status_strip_rect(i: int, e: Dictionary) -> Rect2:
	var x := APERTURE.end.x - STATUS_STRIP_W * (i + 1)
	var h := APERTURE.size.y * clampf(float(e.fraction), 0.0, 1.0)
	return Rect2(x, APERTURE.end.y - h, STATUS_STRIP_W, h)


func _draw() -> void:
	var k := size / SIZE if size.x > 0.0 and size.y > 0.0 else Vector2.ONE
	draw_set_transform(Vector2.ZERO, 0.0, k)
	var r := Rect2(Vector2.ZERO, SIZE)
	var back := Color("1d2031") if party else Color("17161b")
	draw_rect(APERTURE, back)
	if portrait_texture != null:
		draw_texture_rect(portrait_texture, APERTURE, false)
	else:
		var p := UiTheme.portrait(portrait_id, party)
		if p != null:
			draw_texture_rect(p, r, false)
	if injury > 0.0:
		var c := UiTokens.SHIMMER if injury_shimmer else UiTokens.HUD_INJURY
		var ir := injury_rect()
		draw_rect(ir, Color(c, UiTokens.HUD_INJURY_ALPHA))
		# A brighter edge on the injury boundary so it reads against any portrait.
		draw_line(ir.position, Vector2(ir.end.x, ir.position.y), Color(c.lightened(0.4), 0.9), 1.0)
	var shown := shown_statuses()
	for i in shown.size():
		_draw_strip(status_strip_rect(i, shown[i]), shown[i])
	var frame := UiTheme.tex("ui_portrait_frame_party" if party else "ui_portrait_frame_enemy")
	if frame != null:
		draw_texture_rect(frame, r, false)
	else:
		draw_rect(APERTURE, UiTokens.IVORY if party else UiTokens.WARNING, false, 3.0)
	if current:
		var ov := UiTheme.tex("ui_portrait_overlay_current")
		if ov != null:
			draw_texture_rect(ov, r, false)
		else:
			draw_rect(r.grow(-3), UiTokens.GOLD, false, 3.0)
	elif is_hovered():
		draw_rect(APERTURE, Color(1, 1, 1, 0.08))
	if not shown.is_empty():
		# The first status's icon in the top-right corner (every status is named in the tooltip).
		var at := Rect2(Vector2(SIZE.x - STATUS_ICON, 0.0), Vector2(STATUS_ICON, STATUS_ICON))
		UiStatusOverlay.draw_icon(self, at, shown[0])
	var b := badge_id()
	if b != "":
		var t := UiTheme.tex(b)
		var at := Rect2(SIZE - BADGE - Vector2(2, 2), BADGE)
		if t != null:
			draw_texture_rect(t, at, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## One status strip: the status colour with diagonal hatching (never colour alone) on a faint
## full-height track, and a tick where standard severity starts. Advanced severity pulses (steady
## with reduced effects).
func _draw_strip(sr: Rect2, e: Dictionary) -> void:
	var c: Color = e.color
	var track := Rect2(sr.position.x, APERTURE.position.y, sr.size.x, APERTURE.size.y)
	draw_rect(track, Color(0.04, 0.06, 0.1, 0.4))
	if sr.size.y > 0.0:
		draw_rect(sr, Color(c, minf(1.0, UiStatusOverlay.stripe_alpha(e.severity, _t) + 0.25)))
		var hatch := Color(c.lightened(0.65), 0.9)
		var w := sr.size.x
		var y := sr.end.y
		while y - w >= sr.position.y:
			draw_line(Vector2(sr.position.x, y), Vector2(sr.end.x, y - w), hatch, 1.0)
			y -= 4.0
	var my := APERTURE.end.y - APERTURE.size.y * float(e.standard_fraction)
	draw_line(Vector2(track.position.x - 1.0, my), Vector2(track.end.x, my), Color(c.lightened(0.5), 0.95), 1.0)
	draw_line(track.position, Vector2(track.position.x, track.end.y), Color(0, 0, 0, 0.5), 1.0)
