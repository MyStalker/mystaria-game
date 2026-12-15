class_name HudProfessionsPage
extends HBoxContainer
## The Professions page of the pack window (N03): one symbol-first tile per profession the game
## implements (from XpTracks, so a new skill appears by itself), and for the selected one its
## level and XP, the tier guide (which levels each tier spans and where the next opens) and its
## step records: the best grade reached by hand at every step and the XP an improvement would
## still pay. Repeating a grade already reached pays nothing (CraftProgress.award_manual), so a
## step at the top grade reads "Top grade".
##
##   (badge) Mining      Level 2      | Blacksmithing                         Level 1
##   (badge) Blacksmithing Level 1    | Tiers   Boughsteel basics  levels 1-20  0 / 640 XP
##                                    | Records Boughsteel pickaxe   [C] Alloy  [ ] Smelt ...

## One tile per profession, in XpTracks order (exposed for tests).
var tiles: Array[Button] = []
## The tiles' XP bars, in the same order (exposed for tests).
var xp_bars: Array[UiXpBar] = []
var selected := &""

var _tile_col: VBoxContainer
var _detail: VBoxContainer
var _group := ButtonGroup.new()


func _init() -> void:
	name = "ProfessionsPage"
	add_theme_constant_override("separation", UiTokens.SPACE_XL)
	_tile_col = VBoxContainer.new()
	_tile_col.custom_minimum_size.x = UiTokens.PROFESSION_TILE_WIDTH
	_tile_col.add_theme_constant_override("separation", UiTokens.SPACE_M)
	add_child(_tile_col)
	var t := Label.new()
	t.text = "Professions"
	t.theme_type_variation = &"SectionLabel"
	_tile_col.add_child(t)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", HudHeroPage._panel_box())
	add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", UiTokens.SPACE_L)
	scroll.add_child(pad)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", UiTokens.SPACE_M)
	pad.add_child(_detail)


## Professions the game implements: every XP track except combat.
static func professions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in XpTracks.all():
		if t.get("kind") == &"skill":
			out.append(t)
	return out


func refresh() -> void:
	var tracks := professions()
	while tiles.size() < tracks.size():
		_add_tile()
	for i in tiles.size():
		tiles[i].visible = i < tracks.size()
		if i < tracks.size():
			xp_bars[i].show_track(tracks[i])
			tiles[i].set_meta("id", tracks[i].id)
			tiles[i].tooltip_text = xp_bars[i].tooltip_text
	if tracks.is_empty():
		return
	var keep := tracks.any(func(t: Dictionary) -> bool: return t.id == selected)
	select(selected if keep else tracks[0].id)


func select(id: StringName) -> void:
	selected = id
	for b in tiles:
		b.set_pressed_no_signal(b.visible and b.get_meta("id", &"") == id)
	HudHeroPage._clear(_detail)
	var track := XpTracks.track(id)
	if track.is_empty():
		return
	var head := HBoxContainer.new()
	_detail.add_child(head)
	var title := Label.new()
	title.text = track.label
	title.theme_type_variation = &"DisplayTitle"
	title.add_theme_font_size_override("font_size", UiTokens.FONT_SECTION)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var lvl := Label.new()
	lvl.text = "Level %d" % track.level
	lvl.theme_type_variation = &"DisplayTitle"
	lvl.add_theme_font_size_override("font_size", UiTokens.FONT_SECTION)
	head.add_child(lvl)
	var numbers := "%d / %d XP to level %d" % [track.into, track.needed, track.level + 1] if track.needed > 0 else "Highest level"
	_detail.add_child(HudHeroPage._line("%s.   %d XP in all." % [numbers, track.total], UiTokens.TEXT_DIM))
	if not ProfessionSummary.is_crafting(id):
		if String(track.get("detail", "")) != "":
			_detail.add_child(HudHeroPage._line(track.detail, UiTokens.TEXT_DIM))
		return
	_detail.add_child(HudHeroPage._divider())
	_detail.add_child(_section("Tiers"))
	for tier in ProfessionSummary.tiers(id):
		_detail.add_child(_tier_line(tier))
	_detail.add_child(HudHeroPage._divider())
	_detail.add_child(_section("Step records"))
	_detail.add_child(HudHeroPage._line("Each step pays XP once per grade: repeating a grade already reached pays nothing, a better grade pays the difference.", UiTokens.TEXT_DIM))
	for r in ProfessionSummary.recipes(id):
		_detail.add_child(_recipe_block(r))


## The detail panel's text, top to bottom (tests).
func detail_text() -> String:
	var out := PackedStringArray()
	_collect(_detail, out)
	return "\n".join(out)


func _collect(n: Node, out: PackedStringArray) -> void:
	for c in n.get_children():
		if c is Label:
			out.append((c as Label).text)
		_collect(c, out)


# --- Pieces ---------------------------------------------------------------------------------

func _add_tile() -> void:
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = _group
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(UiTokens.PROFESSION_TILE_WIDTH, UiTokens.PROFESSION_BADGE.y + UiTokens.SPACE_L * 2)
	for state in ["normal", "disabled"]:
		b.add_theme_stylebox_override(state, _tile_box(Color(UiTokens.NIGHT, 0.55), false))
	b.add_theme_stylebox_override("hover", _tile_box(UiTokens.CHAR_ROW_HOVER, false))
	b.add_theme_stylebox_override("pressed", _tile_box(UiTokens.CHAR_ROW_SELECTED, true))
	b.add_theme_stylebox_override("hover_pressed", _tile_box(UiTokens.CHAR_ROW_SELECTED, true))
	b.add_theme_stylebox_override("focus", HudHeroPage._focus_box())
	var bar := UiXpBar.new()
	bar.set_badge_size(UiTokens.PROFESSION_BADGE)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.offset_left = UiTokens.SPACE_M
	bar.offset_right = -UiTokens.SPACE_L
	bar.offset_top = UiTokens.SPACE_S
	bar.offset_bottom = -UiTokens.SPACE_S
	b.add_child(bar)
	b.pressed.connect(func() -> void: select(b.get_meta("id", &"")))
	b.focus_entered.connect(func() -> void:
		var id: StringName = b.get_meta("id", &"")
		if id != selected:
			select(id))
	_tile_col.add_child(b)
	tiles.append(b)
	xp_bars.append(bar)


static func _tile_box(bg: Color, edge: bool) -> StyleBoxFlat:
	var sb := HudHeroPage._row_box(bg, edge)
	sb.border_color = UiTokens.CHAR_ROW_EDGE if edge else UiTokens.CHAR_PANEL_BORDER
	sb.set_border_width_all(1)
	if edge:
		sb.border_width_left = 3
	return sb


static func _section(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"SectionLabel"
	return l


## "Boughsteel basics   Levels 1-20   12 / 640 XP   (next tier opens at 576)".
static func _tier_line(tier: Dictionary) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", UiTokens.SPACE_L)
	var name := Label.new()
	name.text = tier.name
	name.theme_type_variation = &"DisplayLabel"
	name.add_theme_color_override("font_color", UiTokens.TEXT if tier.unlocked else UiTokens.TEXT_DIM)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(name)
	var levels := Label.new()
	levels.theme_type_variation = &"DenseLabel"
	levels.text = "Levels %d to %d" % [tier.first_level, tier.last_level] if tier.unlocked else "Opens at level %d" % tier.first_level
	line.add_child(levels)
	var xp := Label.new()
	xp.theme_type_variation = &"DenseLabel"
	xp.text = "%d / %d XP (its last level at %d)" % [tier.earned, tier.total, tier.opens_next_at]
	line.add_child(xp)
	return line


## A recipe's name and one chip per step: the best grade reached by hand, the step, and the XP an
## improvement would still pay.
static func _recipe_block(r: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	var head := HBoxContainer.new()
	box.add_child(head)
	var name := Label.new()
	name.text = r.name
	name.theme_type_variation = &"DisplayLabel"
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name)
	var left := Label.new()
	left.theme_type_variation = &"DenseLabel"
	left.text = "%d XP still to earn" % r.xp_left if r.xp_left > 0 else "Every step at the top grade"
	if r.xp_left > 0:
		left.add_theme_color_override("font_color", UiTokens.CHAR_PER_POINT)
	head.add_child(left)
	var steps := HFlowContainer.new()
	steps.add_theme_constant_override("h_separation", UiTokens.SPACE_S)
	steps.add_theme_constant_override("v_separation", UiTokens.SPACE_S)
	box.add_child(steps)
	for s: Dictionary in r.steps:
		steps.add_child(_step_chip(s))
	return box


static func _step_chip(s: Dictionary) -> Control:
	var cell := HBoxContainer.new()
	cell.custom_minimum_size.x = UiTokens.RECORD_STEP_WIDTH
	cell.add_theme_constant_override("separation", UiTokens.SPACE_S)
	var chip := PanelContainer.new()
	chip.custom_minimum_size = UiTokens.RECORD_GRADE_CHIP
	var sb := StyleBoxFlat.new()
	var letter: String = s.best
	sb.bg_color = UiTokens.grade_color(StringName(letter)) if letter != "" else UiTokens.RECORD_NONE
	sb.set_corner_radius_all(4)
	chip.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = letter if letter != "" else "-"
	l.theme_type_variation = &"DisplayLabel"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", UiTokens.GRADE_TEXT.get(StringName(letter), UiTokens.TEXT_DIM))
	chip.add_child(l)
	cell.add_child(chip)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	var n := Label.new()
	n.text = s.name
	n.theme_type_variation = &"DenseLabel"
	n.add_theme_color_override("font_color", UiTokens.TEXT)
	col.add_child(n)
	var x := Label.new()
	x.theme_type_variation = &"DenseLabel"
	x.text = "+%d XP left" % s.xp_left if s.xp_left > 0 else "Top grade"
	col.add_child(x)
	cell.add_child(col)
	var tip := "%s: %s." % [s.name, "best grade %s" % letter if letter != "" else "not passed by hand yet"]
	tip += "\n%d of %d XP still to earn by a better grade." % [s.xp_left, s.xp_value] if s.xp_left > 0 else "\nAll of its XP earned."
	tip += "\n%d record%s kept." % [s.records, "" if s.records == 1 else "s"]
	cell.tooltip_text = tip
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	return cell
