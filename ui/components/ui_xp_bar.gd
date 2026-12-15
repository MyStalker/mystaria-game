class_name UiXpBar
extends HBoxContainer
## One experience track (XpTracks: combat XP or any skill) as a level badge and a bar.
##
##   (badge)  NAME ............................ Level 4
##            [=========bar============          ]
##            45 / 120 XP to level 5        345 XP in all
##
## The badge is the track's symbol in a ring with the level on a plate underneath. Combat uses the
## gold fill, skills the green one, so the two read apart at a glance. Painted art drops in by id:
## "ui_xp_level_badge" (ring), the track's own "icon" (symbol) and the bar fills
## "ui_bar_fill_xp_combat" / "ui_bar_fill_xp_skill"; until then the item icon and existing fills
## stand in. `compact` is one slim row (HUD feed); otherwise the full card row.

var compact := false
var track: Dictionary = {}
## Extra XP drawn as a bright stretch at the end of the fill (the HUD feed's "just gained").
var gained := 0

var bar: UiResourceBar
var _badge: Control
var _name: Label
var _level: Label
var _numbers: Label
var _total: Label
var _gain_marks: Control


func _init(p_compact: bool = false) -> void:
	compact = p_compact
	name = "XpBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE if compact else Control.MOUSE_FILTER_PASS
	add_theme_constant_override("separation", UiTokens.SPACE_S if compact else UiTokens.SPACE_M)
	_badge = Control.new()
	_badge.custom_minimum_size = Vector2(34, 34) if compact else Vector2(60, 60)
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.draw.connect(_draw_badge)
	add_child(_badge)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 1 if compact else UiTokens.SPACE_XS)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	_name = _label(UiTokens.FONT_DENSE if compact else UiTokens.FONT_BODY + 2, UiTokens.TEXT)
	_name.add_theme_font_override("font", UiTheme.display_font())
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_name)
	_level = _label(UiTokens.FONT_DENSE if compact else UiTokens.FONT_BODY, UiTokens.GOLD)
	_level.add_theme_font_override("font", UiTheme.display_font())
	head.add_child(_level)
	bar = UiResourceBar.new()
	bar.custom_minimum_size = Vector2(150 if compact else 240, 12 if compact else 20)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bar)
	_gain_marks = Control.new()
	_gain_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gain_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gain_marks.draw.connect(_draw_gain)
	bar.add_child(_gain_marks)
	var foot := HBoxContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.visible = not compact
	col.add_child(foot)
	_numbers = _label(UiTokens.FONT_DENSE, UiTokens.TEXT_DIM)
	_numbers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_numbers)
	_total = _label(UiTokens.FONT_DENSE, UiTokens.TEXT_DIM)
	foot.add_child(_total)


func _label(size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", 3 if compact else 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Shows a track Dictionary from XpTracks (see there for the keys).
func show_track(t: Dictionary, p_gained: int = 0) -> void:
	track = t
	gained = p_gained
	var skill: bool = t.get("kind", &"skill") == &"skill"
	bar.kind = &"xp_skill" if skill else &"xp_combat"
	var needed: int = t.get("needed", 0)
	bar.max_value = maxf(needed, 1)
	bar.value = t.get("into", 0) if needed > 0 else bar.max_value
	_name.text = String(t.get("label", "")).to_upper() if compact else String(t.get("label", ""))
	_level.text = ("Lv %d" if compact else "Level %d") % int(t.get("level", 1))
	_numbers.text = "%d / %d XP to level %d" % [t.get("into", 0), needed, int(t.get("level", 1)) + 1] if needed > 0 else "Highest level"
	_total.text = "%d XP in all" % int(t.get("total", 0))
	var lines := PackedStringArray(["%s, level %d" % [t.get("label", ""), t.get("level", 1)]])
	lines.append(_numbers.text + ".")
	lines.append(_total.text + ".")
	if String(t.get("detail", "")) != "":
		lines.append(t.detail)
	tooltip_text = "\n".join(lines)
	_badge.queue_redraw()
	_gain_marks.queue_redraw()


## Badge size (the symbol-first profession tiles use a larger one than the default card row).
func set_badge_size(s: Vector2) -> void:
	_badge.custom_minimum_size = s
	_badge.queue_redraw()


func level_text() -> String:
	return _level.text


func numbers_text() -> String:
	return _numbers.text


func _make_custom_tooltip(for_text: String) -> Object:
	return UiTooltip.build(for_text)


func _draw_gain() -> void:
	if gained <= 0 or track.is_empty():
		return
	var r := Rect2(Vector2.ZERO, bar.size)
	var k := r.size.y / UiResourceBar.CANVAS.y
	var inner := r.grow(-UiResourceBar.RIM * k)
	var f := bar.fraction()
	var g := clampf(float(gained) / float(maxi(int(track.get("needed", 1)), 1)), 0.0, f)
	var x1 := inner.position.x + inner.size.x * f
	var x0 := inner.position.x + inner.size.x * (f - g)
	_gain_marks.draw_rect(Rect2(x0, inner.position.y, x1 - x0, inner.size.y), Color(1, 1, 1, 0.45))


## Ring, symbol and level plate.
func _draw_badge() -> void:
	var s := _badge.size
	var c := s * 0.5
	var radius := minf(s.x, s.y) * 0.5 - 1.0
	var skill: bool = track.get("kind", &"skill") == &"skill"
	var accent := UiTokens.XP_SKILL if skill else UiTokens.XP_COMBAT
	var ring := UiTheme.tex("ui_xp_level_badge")
	if ring != null:
		_badge.draw_texture_rect(ring, Rect2(Vector2.ZERO, s), false)
	else:
		_badge.draw_circle(c, radius, Color(UiTokens.NIGHT, 0.92))
		_badge.draw_arc(c, radius - 1.0, 0, TAU, 40, accent, 2.0, true)
		_badge.draw_arc(c, radius - 4.0, 0, TAU, 40, Color(UiTokens.GOLD, 0.45), 1.0, true)
	var icon := UiTheme.tex(String(track.get("icon", "")))
	if icon == null:
		icon = UiTheme.item_icon_by_id(String(track.get("item", "")))
	if icon != null:
		var isz := Vector2(radius, radius) * 1.3
		_badge.draw_texture_rect(icon, Rect2(c - isz * 0.5 - Vector2(0, radius * 0.08), isz), false)
	# Level plate.
	var font := UiTheme.display_font(700)
	var fs := int(radius * 0.62)
	var text := str(track.get("level", 1))
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var plate := Rect2(c.x - maxf(tw * 0.5 + 6, radius * 0.45), s.y - fs - 4, maxf(tw + 12, radius * 0.9), fs + 4)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiTokens.INK, 0.95)
	sb.border_color = accent
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(int(plate.size.y * 0.5))
	_badge.draw_style_box(sb, plate)
	_badge.draw_string(font, Vector2(c.x - tw * 0.5, plate.end.y - fs * 0.22 - 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTokens.IVORY)
