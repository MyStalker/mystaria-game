class_name HudXpFeed
extends VBoxContainer
## When any experience track gains XP (combat, mining, blacksmithing...), a slim XP bar for that
## track slides in at the right edge under the minimap with "+N", holds for a few seconds and
## fades. Gains close together add up on the same bar; a level-up holds it a little longer.
## Reads XpTracks a few times a second, so no system has to call it.

const POLL_SECONDS := 0.25
const HOLD_SECONDS := 3.0
const LEVEL_UP_HOLD := 4.5
const FADE_SECONDS := 0.6
const MAX_ROWS := 3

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
	offset_left = -352
	offset_right = -18
	offset_top = 336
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
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiTokens.NIGHT, 0.82)
	sb.border_color = Color(UiTokens.GOLD, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = UiTokens.SPACE_S
	sb.content_margin_right = UiTokens.SPACE_M
	sb.content_margin_top = UiTokens.SPACE_XS
	sb.content_margin_bottom = UiTokens.SPACE_XS
	panel.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var bar := UiXpBar.new(true)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bar)
	var gain := Label.new()
	gain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gain.add_theme_font_override("font", UiTheme.display_font(700))
	gain.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE + 2)
	gain.custom_minimum_size.x = 96
	gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gain.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(gain)
	add_child(panel)
	return { "row": panel, "bar": bar, "gain": gain, "gained": 0, "time": 0.0 }
