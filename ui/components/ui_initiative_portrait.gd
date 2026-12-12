class_name UiInitiativePortrait
extends BaseButton
## One initiative portrait (combat UI pack 1.1), drawn bottom to top:
## dark backing (keeps the ivory question-mark placeholder legible on both factions) → character
## portrait (portrait_<id>, question-mark placeholders until final art) → faction frame
## (ui_portrait_frame_party / _enemy; different silhouettes, not colour alone) → gold current-turn
## overlay → state badge in the bottom-right corner. Name and HP stay live text under it.
##
## The portrait canvas, aperture, anchor and hit region are fixed at 72x72, so final art can be
## swapped in by replacing the PNG with the same id; nothing here changes.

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

var portrait_id := "":
	set(v):
		portrait_id = v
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


func _init() -> void:
	custom_minimum_size = SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


## The badge texture id showing now ("" for none).
func badge_id() -> String:
	return STATE_BADGES.get(badge_state, "")


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, SIZE)
	var back := Color("1d2031") if party else Color("17161b")
	draw_rect(APERTURE, back)
	var p := UiTheme.portrait(portrait_id, party)
	if p != null:
		draw_texture_rect(p, r, false)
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
	var b := badge_id()
	if b != "":
		var t := UiTheme.tex(b)
		var at := Rect2(SIZE - BADGE - Vector2(2, 2), BADGE)
		if t != null:
			draw_texture_rect(t, at, false)
