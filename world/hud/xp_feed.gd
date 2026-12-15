class_name HudXpFeed
extends VBoxContainer
## When any experience track gains XP (combat, mining, blacksmithing...), a slim XP bar for that
## track slides in at the right edge under the minimap with "+N", holds for a few seconds and
## fades. Gains close together add up on the same bar; a level-up holds it a little longer.
## Reads XpTracks a few times a second, so no system has to call it.
##
## R4 toasts: with the HUD's `placement` set, the bars take the first free place under the
## minimap instead of a fixed spot: they slide down past the quest tracker, the debug text, End
## Combat or anything else open on the right, and back up when it closes; with no room down the
## right edge they go left of whatever blocks them (HudPlacement). Without a placement (a bare
## feed in a test or preview) they keep the old fixed spot.

const POLL_SECONDS := 0.25
const HOLD_SECONDS := 3.0
const LEVEL_UP_HOLD := 4.5
const FADE_SECONDS := 0.6
const MAX_ROWS := 3
## Width of the bars and their right margin (1080p root units).
const WIDTH := 334.0
const RIGHT_MARGIN := 18.0
## The old fixed top (under the 1080p minimap), used without a placement.
const FIXED_TOP := 336.0

## Where free space is (set by the HUD); null keeps the fixed spot.
var placement: HudPlacement

var _totals := {}
var _poll := 0.0
## id -> { "row": PanelContainer, "bar": UiXpBar, "gain": Label, "gained": int, "time": float }
var _rows := {}


func _init() -> void:
	name = "XpFeed"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", UiTokens.SPACE_S)
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -RIGHT_MARGIN - WIDTH
	offset_right = -RIGHT_MARGIN
	offset_top = FIXED_TOP
	grow_horizontal = Control.GROW_DIRECTION_BEGIN


func _ready() -> void:
	_snapshot()


func _snapshot() -> void:
	for t in XpTracks.all():
		_totals[t.id] = t.total


func _process(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL_SECONDS
		_check()
	for id in _rows.keys():
		var r: Dictionary = _rows[id]
		r.time -= delta
		var a := clampf(r.time / FADE_SECONDS, 0.0, 1.0)
		r.row.modulate.a = a
		if r.time <= 0.0:
			r.row.queue_free()
			_rows.erase(id)
	place()


## Moves the bars to the first free place under the minimap (see the header). Called every frame.
func place() -> void:
	if placement == null or placement.root == null or _rows.is_empty():
		return
	var area := placement.root.size
	var h := get_combined_minimum_size().y
	var pref := Rect2(Vector2(area.x - RIGHT_MARGIN - WIDTH, placement.edge), Vector2(WIDTH, h))
	var spot := placement.find_spot(pref, HudPlacement.DOWN, HudPlacement.LEFT)
	var left := roundf(spot.x - area.x)
	if not is_equal_approx(offset_left, left) or not is_equal_approx(offset_top, spot.y):
		offset_left = left
		offset_right = left + WIDTH
		offset_top = roundf(spot.y)
		offset_bottom = offset_top + h


## The bars' rect in the placement root's space (an empty rect while nothing shows).
func shown_rect() -> Rect2:
	if _rows.is_empty() or placement == null:
		return Rect2()
	return placement.rect_of(self)


func _check() -> void:
	for t in XpTracks.all():
		var before: int = _totals.get(t.id, t.total)
		_totals[t.id] = t.total
		if t.total > before:
			show_gain(t, t.total - before)
		elif t.total < before:
			# A reset (new game, tests): follow it silently.
			pass


## Shows (or tops up) the bar for track `t` with `amount` just gained.
func show_gain(t: Dictionary, amount: int) -> void:
	var r: Dictionary = _rows.get(t.id, {})
	if r.is_empty():
		if _rows.size() >= MAX_ROWS:
			var oldest: StringName = _rows.keys()[0]
			_rows[oldest].row.queue_free()
			_rows.erase(oldest)
		r = _make_row()
		_rows[t.id] = r
	var leveled: bool = r.get("level", t.level) < t.level
	r.level = t.level
	r.gained += amount
	r.bar.show_track(t, r.gained)
	r.gain.text = "LEVEL %d!" % t.level if leveled else "+%d XP" % r.gained
	r.gain.add_theme_color_override("font_color", UiTokens.GOLD if leveled or t.kind == &"combat" else UiTokens.XP_SKILL)
	r.time = maxf(r.time, LEVEL_UP_HOLD if leveled else HOLD_SECONDS) + FADE_SECONDS
	r.row.modulate.a = 1.0


func visible_tracks() -> Array:
	return _rows.keys()


func _make_row() -> Dictionary:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The HUD's message pill (F5), so XP rows match prompts and hints.
	panel.theme_type_variation = &"HudMessage"
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var bar := UiXpBar.new(true)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bar)
	var gain := Label.new()
	gain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gain.add_theme_font_override("font", UiTheme.display_font(700))
	gain.add_theme_font_size_override("font_size", UiTheme.font_px(UiTokens.FONT_DENSE + 2))
	gain.custom_minimum_size.x = 96 * UiTheme.text_scale()
	gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gain.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(gain)
	add_child(panel)
	return { "row": panel, "bar": bar, "gain": gain, "gained": 0, "time": 0.0 }
