class_name HudHeroPage
extends HBoxContainer
## The Hero page of the pack window (N03): Rascal's card (hero level, the five attributes and
## what each one feeds), his combat experience, and every derived number with an inspectable
## breakdown of what adds up to it.
##
##   [ivory card]              Combat XP bar ...................................
##   Rascal                    Derived numbers        | Health               151
##   Hero level 2              > Health        151    | Base                 115
##   Strength           13     > Mana          100    | Endurance 9          +36
##     Weapon damage, ...      > ...                  | +4 health for each Endurance point
##
## Everything shown comes from HeroStats (which reads HeroSheet, CombatRules and the settings).
## Attribute allocation, its preview and confirmation, training points and advisory builds have no
## rules in the game yet, so this page has no controls for them.

## The combat XP bar (exposed for tests).
var xp_bar: UiXpBar
## One selectable row per derived number, by id (exposed for tests).
var stat_rows: Dictionary = {}
var selected := &"health"

var _level: Label
var _attr_box: VBoxContainer
var _gear_box: VBoxContainer
var _list: VBoxContainer
var _detail: VBoxContainer
var _group := ButtonGroup.new()
var _rows: Array[Dictionary] = []


func _init() -> void:
	name = "HeroPage"
	add_theme_constant_override("separation", UiTokens.SPACE_XL)

	# Left: the ivory card.
	var card := PanelContainer.new()
	card.theme_type_variation = &"IvoryPanel"
	card.custom_minimum_size = Vector2(UiTokens.CHAR_CARD_WIDTH, 0)
	add_child(card)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	card.add_child(left)
	var name_label := Label.new()
	name_label.text = "Rascal"
	name_label.theme_type_variation = &"DisplayInkLabel"
	name_label.add_theme_font_size_override("font_size", UiTokens.FONT_TITLE)
	left.add_child(name_label)
	_level = Label.new()
	_level.theme_type_variation = &"DisplayInkLabel"
	left.add_child(_level)
	left.add_child(_gap(UiTokens.SPACE_S))
	left.add_child(_ink_heading("Attributes"))
	_attr_box = VBoxContainer.new()
	_attr_box.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	left.add_child(_attr_box)
	left.add_child(_gap(UiTokens.SPACE_S))
	left.add_child(_ink_heading("Combat gear"))
	_gear_box = VBoxContainer.new()
	_gear_box.add_theme_constant_override("separation", 0)
	left.add_child(_gear_box)

	# Right: combat XP, the derived numbers and the breakdown of the selected one.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", UiTokens.SPACE_L)
	add_child(right)
	xp_bar = UiXpBar.new()
	right.add_child(xp_bar)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", UiTokens.SPACE_L)
	right.add_child(body)
	_list = VBoxContainer.new()
	_list.custom_minimum_size.x = UiTokens.CHAR_STAT_LIST_WIDTH
	_list.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	body.add_child(_list)
	var t := Label.new()
	t.text = "Derived numbers"
	t.theme_type_variation = &"SectionLabel"
	_list.add_child(t)
	for id: StringName in HeroStats.DERIVED_ORDER:
		var row := _stat_row(id)
		_list.add_child(row)
		stat_rows[id] = row
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _panel_box())
	body.add_child(panel)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", UiTokens.SPACE_S)
	panel.add_child(_detail)


func refresh() -> void:
	var hero := HeroSheet.get_persistent()
	var inv_cfg: InventoryConfig = load(Inventory.CONFIG_PATH)
	var mana := mana_max()
	_level.text = "Hero level %d" % hero.progression.level()
	xp_bar.show_track(XpTracks.combat())
	_clear(_attr_box)
	for a in HeroStats.attributes(hero, inv_cfg, mana):
		var line := HBoxContainer.new()
		var k := Label.new()
		k.text = a.label
		k.theme_type_variation = &"DisplayInkLabel"
		k.add_theme_color_override("font_color", UiTokens.TEXT_ON_IVORY_DIM)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(k)
		var v := Label.new()
		v.text = a.text
		v.theme_type_variation = &"DisplayInkLabel"
		line.add_child(v)
		_attr_box.add_child(line)
		var feeds := Label.new()
		feeds.theme_type_variation = &"InkDenseLabel"
		feeds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		feeds.text = ", ".join(a.feeds) if not a.feeds.is_empty() else "Not used by the game's rules yet"
		_attr_box.add_child(feeds)
	_clear(_gear_box)
	for e: CombatEquipmentDef in [hero.weapon, hero.armor]:
		if e == null:
			continue
		var g := Label.new()
		g.theme_type_variation = &"InkDenseLabel"
		g.text = e.display_name + ("" if e.rating_override >= 0 else "   grade %s" % e.grade)
		_gear_box.add_child(g)
	_rows = HeroStats.derived(hero, inv_cfg, mana)
	for r in _rows:
		var row: Button = stat_rows[r.id]
		row.get_meta("value").text = r.text
	select(selected)


## The mana maximum the game uses (the survival settings), as the vitals bar shows it.
static func mana_max() -> float:
	var stats := SurvivalFeature.persistent_stats
	return stats.config.max_mana if stats != null else SurvivalFeature.DEFAULT_CONFIG.max_mana


## Shows the breakdown of one derived number.
func select(id: StringName) -> void:
	selected = id
	# set_pressed_no_signal does not release the group's other buttons, so do it here.
	for k: StringName in stat_rows:
		(stat_rows[k] as Button).set_pressed_no_signal(k == id)
	_clear(_detail)
	var r := row_data(id)
	if r.is_empty():
		return
	var head := HBoxContainer.new()
	_detail.add_child(head)
	var title := Label.new()
	title.text = r.label
	title.theme_type_variation = &"DisplayTitle"
	title.add_theme_font_size_override("font_size", UiTokens.FONT_SECTION)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var total := Label.new()
	total.text = r.text
	total.theme_type_variation = &"DisplayTitle"
	head.add_child(total)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", UiTokens.SPACE_L)
	grid.add_theme_constant_override("v_separation", UiTokens.SPACE_XS)
	_detail.add_child(grid)
	for p: Array in r.parts:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var k := Label.new()
		k.text = p[0]
		k.theme_type_variation = &"DisplayLabel"
		cell.add_child(k)
		if String(p[2]) != "":
			var d := Label.new()
			d.text = p[2]
			d.theme_type_variation = &"DenseLabel"
			cell.add_child(d)
		grid.add_child(cell)
		var amount := Label.new()
		amount.text = p[1]
		amount.theme_type_variation = &"DisplayLabel"
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		amount.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		grid.add_child(amount)
	if String(r.result) != "":
		_detail.add_child(_line(r.result, UiTokens.TEXT_DIM))
	_detail.add_child(_divider())
	for p: String in r.per_point:
		_detail.add_child(_line(p, UiTokens.CHAR_PER_POINT))
	if String(r.note) != "":
		_detail.add_child(_line(r.note, UiTokens.TEXT_DIM))


func row_data(id: StringName) -> Dictionary:
	for r in _rows:
		if r.id == id:
			return r
	return {}


## The breakdown panel's text, top to bottom (tests).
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

func _stat_row(id: StringName) -> Button:
	var b := Button.new()
	b.name = "Stat_" + String(id)
	b.toggle_mode = true
	b.button_group = _group
	b.custom_minimum_size = Vector2(0, UiTokens.CHAR_STAT_ROW_HEIGHT)
	b.focus_mode = Control.FOCUS_ALL
	for state in ["normal", "disabled"]:
		b.add_theme_stylebox_override(state, _row_box(Color(0, 0, 0, 0), false))
	b.add_theme_stylebox_override("hover", _row_box(UiTokens.CHAR_ROW_HOVER, false))
	b.add_theme_stylebox_override("pressed", _row_box(UiTokens.CHAR_ROW_SELECTED, true))
	b.add_theme_stylebox_override("hover_pressed", _row_box(UiTokens.CHAR_ROW_SELECTED, true))
	b.add_theme_stylebox_override("focus", _focus_box())
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = UiTokens.SPACE_M
	line.offset_right = -UiTokens.SPACE_M
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(line)
	var k := Label.new()
	k.text = HeroStats.label_of(id)
	k.theme_type_variation = &"DisplayLabel"
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(k)
	var v := Label.new()
	v.theme_type_variation = &"DisplayLabel"
	v.add_theme_color_override("font_color", UiTokens.GOLD)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(v)
	b.set_meta("value", v)
	b.pressed.connect(select.bind(id))
	b.focus_entered.connect(func() -> void:
		if selected != id:
			select(id))
	return b


static func _row_box(bg: Color, edge: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(UiTokens.CHAR_ROW_RADIUS)
	if edge:
		sb.border_color = UiTokens.CHAR_ROW_EDGE
		sb.border_width_left = 3
	return sb


static func _focus_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = UiTokens.FOCUS_RING
	sb.set_border_width_all(UiTokens.FOCUS_RING_WIDTH)
	sb.set_corner_radius_all(UiTokens.CHAR_ROW_RADIUS)
	return sb


static func _panel_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTokens.CHAR_PANEL_BG
	sb.border_color = UiTokens.CHAR_PANEL_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(UiTokens.CHAR_ROW_RADIUS)
	sb.set_content_margin_all(UiTokens.SPACE_L)
	return sb


static func _ink_heading(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"DisplayInkLabel"
	l.add_theme_font_size_override("font_size", UiTokens.FONT_SECTION)
	return l


static func _line(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"DenseLabel"
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func _divider() -> Control:
	var line := ColorRect.new()
	line.color = UiTokens.CHAR_PANEL_BORDER
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()
