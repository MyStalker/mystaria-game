class_name UiDialoguePanel
extends Container
## The approved indigo dialogue panel (UI-DLG-002..007, ASSET_CATALOGUE.md "Assembly
## specification"), assembled live with no text in the art:
## - the nine-slice base, margins L100 T180 R100 B100 (UiTokens.DIALOGUE_SLICE);
## - the left rail at (14, 153), the fixed-size star at floor((w - 86) / 2) + 12, 124, and the
##   right rail from 8 px inside the star's right edge; rails stretch horizontally only;
## - an optional tail (left, or the upward-pointing one) drawn BEHIND the panel, overlapping it
##   by about 12 px, movable along its edge.
## The whole art layer is drawn at UiTokens.DIALOGUE_ART_SCALE (positions above are source px),
## so the approved proportions hold at any panel size. Live content sits on top: the speaker
## name in the header band and the `body` column under the star. Decoration ignores the mouse.

enum Tail { NONE, LEFT, UP }

## Fires on a click on the panel that no child took (the dialogue view uses it to advance).
signal clicked

var tail: Tail = Tail.NONE:
	set(v):
		tail = v
		queue_sort()
## Where the tail sits along its edge, 0..1 (left tail: top to bottom; up tail: left to right).
var tail_offset := 0.5:
	set(v):
		tail_offset = clampf(v, 0.0, 1.0)
		queue_sort()
## How far a tail tucks under the panel (source px). Approved starting value 12.
var tail_overlap := float(UiTokens.DIALOGUE_TAIL_OVERLAP):
	set(v):
		tail_overlap = v
		queue_sort()
var art_scale := UiTokens.DIALOGUE_ART_SCALE:
	set(v):
		art_scale = maxf(v, 0.05)
		update_minimum_size()
		queue_sort()

var art: Control
var base: NinePatchRect
var rail_left: TextureRect
var rail_right: TextureRect
var star: TextureRect
var tail_left: TextureRect
var tail_up: TextureRect
var speaker_label: Label
## Content column under the header (text, choices, hints).
var body: VBoxContainer
var _speaker_side: StringName = &"left"


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	art = Control.new()
	art.name = "Art"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	# Tails first: the panel draws over their joining edge.
	tail_left = _tex_rect(UiTokens.DIALOGUE_TAIL_LEFT, "TailLeft")
	tail_up = _tex_rect(UiTokens.DIALOGUE_TAIL_BOTTOM, "TailUp")
	base = NinePatchRect.new()
	base.name = "Base"
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.texture = UiTheme.tex(UiTokens.DIALOGUE_PANEL)
	var sl: Array = UiTokens.DIALOGUE_SLICE
	base.patch_margin_left = sl[0]
	base.patch_margin_top = sl[1]
	base.patch_margin_right = sl[2]
	base.patch_margin_bottom = sl[3]
	art.add_child(base)
	if base.texture == null:
		var ph := Panel.new()
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ph.add_theme_stylebox_override("panel", UiTheme.placeholder_box(UiTokens.INDIGO))
		ph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		base.add_child(ph)
	rail_left = _tex_rect(UiTokens.DIALOGUE_DIVIDER_LEFT, "RailLeft")
	rail_right = _tex_rect(UiTokens.DIALOGUE_DIVIDER_RIGHT, "RailRight")
	star = _tex_rect(UiTokens.DIALOGUE_DIVIDER_STAR, "Star")
	for r in [rail_left, rail_right]:
		r.stretch_mode = TextureRect.STRETCH_SCALE

	speaker_label = Label.new()
	speaker_label.name = "Speaker"
	speaker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speaker_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	speaker_label.clip_text = true
	speaker_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	speaker_label.add_theme_font_override("font", UiTheme.heading_font(UiTheme.WGHT_BOLD))
	speaker_label.add_theme_font_size_override("font_size", UiTokens.FONT_TITLE)
	speaker_label.add_theme_color_override("font_color", UiTokens.DIALOGUE_SPEAKER_COLOR)
	add_child(speaker_label)
	body = VBoxContainer.new()
	body.name = "Body"
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", UiTokens.SPACE_M)
	add_child(body)
	_apply_tail_visibility()


func _tex_rect(asset_id: String, node_name: String) -> TextureRect:
	var r := TextureRect.new()
	r.name = node_name
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.texture = UiTheme.tex(asset_id)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP
	art.add_child(r)
	return r


## Name in the header band: left of the star for a left-side speaker, right of it otherwise.
func set_speaker(speaker_name: String, side: StringName = &"left") -> void:
	speaker_label.text = speaker_name
	_speaker_side = side
	speaker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if side == &"right" else HORIZONTAL_ALIGNMENT_LEFT
	queue_sort()


# --- Layout (source px are multiplied by art_scale) -----------------------------------------

func _src(v: float) -> float:
	return v * art_scale


## Star x and width at the current size, in source px.
func star_x_src() -> float:
	var sw := _tex_w(star)
	return floorf((size.x / art_scale - sw) / 2.0) + UiTokens.DIALOGUE_STAR_NUDGE_X


## The body's rect in logical px (inside the nine-slice side and bottom margins, under the star).
func body_rect() -> Rect2:
	var sl: Array = UiTokens.DIALOGUE_SLICE
	var top := _src(UiTokens.DIALOGUE_BODY_TOP)
	return Rect2(_src(sl[0]), top, size.x - _src(sl[0] + sl[2]), size.y - top - _src(sl[3]))


## The header band rect for the speaker name, on the speaker's side of the star.
func header_rect() -> Rect2:
	var sl: Array = UiTokens.DIALOGUE_SLICE
	var band: Vector2 = UiTokens.DIALOGUE_HEADER_BAND
	var sx := _src(star_x_src())
	var gap := float(UiTokens.SPACE_L)
	if _speaker_side == &"right":
		var x0 := sx + _src(_tex_w(star)) + gap
		return Rect2(x0, _src(band.x), size.x - _src(sl[2]) - x0, _src(band.y - band.x))
	var x := _src(sl[0])
	return Rect2(x, _src(band.x), sx - gap - x, _src(band.y - band.x))


func _get_minimum_size() -> Vector2:
	var sl: Array = UiTokens.DIALOGUE_SLICE
	var body_min := body.get_combined_minimum_size() if body != null else Vector2.ZERO
	# Never smaller than the fixed parts of the art (corners, header, star).
	var w := maxf(_src(sl[0] + sl[2]) + _src(_tex_w(star)), body_min.x + _src(sl[0] + sl[2]))
	var h := maxf(_src(sl[1] + sl[3]), body_min.y + _src(UiTokens.DIALOGUE_BODY_TOP + sl[3]))
	return Vector2(w, h)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_layout()


func _layout() -> void:
	var s := art_scale
	art.position = Vector2.ZERO
	art.scale = Vector2(s, s)
	art.size = size / s
	var w := art.size.x
	var h := art.size.y
	# Skip the transparent padding and the light edge line (UiTokens.DIALOGUE_EDGE_TRIM): the
	# region starts `t` px in and the margins shrink by `t`, so every slice line stays put.
	var t := float(UiTokens.DIALOGUE_EDGE_TRIM)
	if base.texture != null:
		var ts := base.texture.get_size()
		base.region_rect = Rect2(t, t, ts.x - 2.0 * t, ts.y - 2.0 * t)
	var sl0: Array = UiTokens.DIALOGUE_SLICE
	base.patch_margin_left = sl0[0] - int(t)
	base.patch_margin_top = sl0[1] - int(t)
	base.patch_margin_right = sl0[2] - int(t)
	base.patch_margin_bottom = sl0[3] - int(t)
	base.position = Vector2(t, t)
	base.size = art.size - Vector2(2.0 * t, 2.0 * t)
	var sw := _tex_w(star)
	var sx := star_x_src()
	star.position = Vector2(sx, UiTokens.DIALOGUE_STAR_Y)
	star.size = Vector2(sw, _tex_h(star))
	var rl: Vector2 = UiTokens.DIALOGUE_RAIL_LEFT
	rail_left.position = rl
	rail_left.size = Vector2(maxf(0.0, sx + UiTokens.DIALOGUE_RAIL_LEFT_TUCK - rl.x), _tex_h(rail_left))
	var rx := sx + sw - UiTokens.DIALOGUE_RAIL_RIGHT_TUCK
	rail_right.position = Vector2(rx, rl.y)
	rail_right.size = Vector2(maxf(0.0, w - UiTokens.DIALOGUE_RAIL_RIGHT_INSET - rx), _tex_h(rail_right))
	# Tails keep their native size and slide along their edge.
	var ov := tail_overlap
	var sl: Array = UiTokens.DIALOGUE_SLICE
	tail_left.size = Vector2(_tex_w(tail_left), _tex_h(tail_left))
	var ly := lerpf(sl[1], h - sl[3] - tail_left.size.y, tail_offset)
	tail_left.position = Vector2(-tail_left.size.x + ov, ly)
	tail_up.size = Vector2(_tex_w(tail_up), _tex_h(tail_up))
	var ux := lerpf(sl[0], w - sl[2] - tail_up.size.x, tail_offset)
	tail_up.position = Vector2(ux, -tail_up.size.y + ov)
	_apply_tail_visibility()
	fit_child_in_rect(speaker_label, header_rect())
	fit_child_in_rect(body, body_rect())


func _apply_tail_visibility() -> void:
	tail_left.visible = tail == Tail.LEFT and tail_left.texture != null
	tail_up.visible = tail == Tail.UP and tail_up.texture != null


func _tex_w(r: TextureRect) -> float:
	return r.texture.get_width() if r.texture != null else 0.0


func _tex_h(r: TextureRect) -> float:
	return r.texture.get_height() if r.texture != null else 0.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		clicked.emit()
