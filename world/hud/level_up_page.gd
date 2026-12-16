class_name HudLevelUpPage
extends HBoxContainer
## The Level Up page of the pack window (work in progress): spend attribute points and training
## points (TP) with +/- steppers, see every derived number before and after, and apply the whole
## plan only with Confirm. Reset drops the plan. Nothing touches the hero sheet before Confirm.
##
##   [ivory card]                         What changes
##   Level up   WORK IN PROGRESS          Derived number      Now   After
##   Hero level 2                         Health              151   155   +4
##   Attribute points  2 left             Mana                 19    20   +1
##   Strength 13   [-] +1 [+]  14         ...
##   ...                                  [breakdown of the selected number, after the plan]
##   Training points   2 left
##   Mana Capacity  rank 0  [-] +1 [+]    Nothing is applied until you confirm.  [Reset] [Confirm]
##   (then Agility, Accuracy, Health, Armor and Damage: HeroTraining.OPTIONS)
##
## Rules come from HeroSheet (budgets, plan_error, preview, apply_plan), HeroTraining (rank prices
## and effects) and HeroStats (derived numbers and their breakdowns). Spending is refused during
## combat (PROGRESSION_RECOVERY_DESIGN.md: unspent TP is spent outside combat). Leveling up does
## not refill health or mana; only the maxima change.

## Emitted after a plan was applied (the window refreshes the carry load and the vitals).
signal confirmed

## The plan being built: {"attributes": {id: points}, "training": {id: ranks}}.
var plan := {"attributes": {}, "training": {}}
## Steppers by key ("attr_str_plus", "train_mana_capacity_minus", ...), for tests.
var steppers: Dictionary = {}
## Before/after table rows by derived id (Buttons), for tests.
var table_rows: Dictionary = {}
var confirm_button: Button
var reset_button: Button
var selected := &"health"

var _level: Label
var _attr_left: Label
var _tp_left: Label
var _status: Label
## The last Confirm's outcome, shown until the plan changes.
var _note := ""
var _note_color := UiTokens.TEXT_DIM
var _attr_rows: Dictionary = {}
var _train_rows: Dictionary = {}
var _detail: VBoxContainer
var _group := ButtonGroup.new()
var _before: Array[Dictionary] = []
var _after: Array[Dictionary] = []


func _init() -> void:
	name = "LevelUpPage"
	custom_minimum_size.x = UiTokens.LEVEL_PAGE_MIN_WIDTH
	add_theme_constant_override("separation", UiTokens.SPACE_XL)

	# Left: the spending card.
	var card := PanelContainer.new()
	card.theme_type_variation = &"IvoryPanel"
	card.custom_minimum_size = Vector2(UiTokens.LEVEL_CARD_WIDTH, 0)
	add_child(card)
	# Six training options make the card taller than the window at 1080p: it scrolls.
	var scroll := ScrollContainer.new()
	scroll.name = "CardScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	scroll.add_child(left)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UiTokens.SPACE_M)
	left.add_child(head)
	var title := Label.new()
	title.text = "Level up"
	title.theme_type_variation = &"DisplayInkLabel"
	title.add_theme_font_size_override("font_size", UiTokens.FONT_TITLE)
	head.add_child(title)
	var wip := Label.new()
	wip.name = "WorkInProgress"
	wip.text = "WORK IN PROGRESS"
	wip.theme_type_variation = &"InkDenseLabel"
	wip.add_theme_color_override("font_color", UiTokens.LEVEL_WIP)
	wip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wip.tooltip_text = "An early version of the level-up screen: layout and wording will change."
	wip.mouse_filter = Control.MOUSE_FILTER_PASS
	head.add_child(wip)
	_level = Label.new()
	_level.theme_type_variation = &"DisplayInkLabel"
	left.add_child(_level)

	left.add_child(HudHeroPage._gap(UiTokens.SPACE_S))
	_attr_left = _budget_line(left, "Attribute points")
	for a: Array in HeroStats.ATTRIBUTES:
		_attr_rows[a[0]] = _stepper_row(left, "attr", a[0], a[1])
	left.add_child(HudHeroPage._gap(UiTokens.SPACE_S))
	_tp_left = _budget_line(left, "Training points")
	for id: StringName in HeroTraining.OPTIONS:
		_train_rows[id] = _stepper_row(left, "train", id, HeroTraining.label(id))
		var effect := Label.new()
		effect.text = HeroTraining.effect_text(id)
		effect.theme_type_variation = &"InkDenseLabel"
		left.add_child(effect)
		_train_rows[id]["effect"] = effect
	var skill_note := Label.new()
	skill_note.text = "Skill points you allocate add half a training point each (rounded down in total)."
	skill_note.theme_type_variation = &"InkDenseLabel"
	skill_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(HudHeroPage._gap(UiTokens.SPACE_XS))
	left.add_child(skill_note)

	# Right: before/after table, the selected number's breakdown, and Reset / Confirm.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", UiTokens.SPACE_M)
	add_child(right)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", UiTokens.SPACE_L)
	right.add_child(body)
	var table := VBoxContainer.new()
	table.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	body.add_child(table)
	var t := Label.new()
	t.text = "What changes"
	t.theme_type_variation = &"SectionLabel"
	table.add_child(t)
	table.add_child(_table_header())
	for id: StringName in HeroStats.DERIVED_ORDER:
		var row := _table_row(id)
		table.add_child(row)
		table_rows[id] = row
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", HudHeroPage._panel_box())
	body.add_child(panel)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", UiTokens.SPACE_S)
	panel.add_child(_detail)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", UiTokens.SPACE_L)
	right.add_child(foot)
	_status = Label.new()
	_status.name = "Status"
	_status.theme_type_variation = &"DenseLabel"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_status)
	reset_button = Button.new()
	reset_button.name = "Reset"
	reset_button.text = "Reset"
	reset_button.theme_type_variation = &"SecondaryButton"
	reset_button.custom_minimum_size = UiTokens.BUTTON_MIN
	reset_button.pressed.connect(reset)
	foot.add_child(reset_button)
	confirm_button = Button.new()
	confirm_button.name = "Confirm"
	confirm_button.text = "Confirm"
	confirm_button.custom_minimum_size = UiTokens.BUTTON_MIN
	confirm_button.pressed.connect(confirm)
	foot.add_child(confirm_button)


# --- Plan -----------------------------------------------------------------------------------

func hero() -> HeroSheet:
	return HeroSheet.get_persistent()


func pending(kind: String, id: StringName) -> int:
	return int((plan["attributes" if kind == "attr" else "training"] as Dictionary).get(id, 0))


func is_empty_plan() -> bool:
	for k in ["attributes", "training"]:
		for id: StringName in plan[k]:
			if int(plan[k][id]) != 0:
				return false
	return true


## The sheet as the plan would leave it.
func after_sheet() -> HeroSheet:
	return hero().preview(plan)


## Adds `delta` to one attribute or training option of the plan if the rules allow it. Returns
## whether the plan changed.
func step(kind: String, id: StringName, delta: int) -> bool:
	if not can_step(kind, id, delta):
		return false
	var key := "attributes" if kind == "attr" else "training"
	var n := pending(kind, id) + delta
	if n == 0:
		(plan[key] as Dictionary).erase(id)
	else:
		plan[key][id] = n
	refresh()
	return true


func can_step(kind: String, id: StringName, delta: int) -> bool:
	if blocked_reason() != "":
		return false
	var n := pending(kind, id) + delta
	if n < 0:
		return false
	var trial := plan.duplicate(true)
	var key := "attributes" if kind == "attr" else "training"
	if n == 0:
		(trial[key] as Dictionary).erase(id)
	else:
		trial[key][id] = n
	return hero().plan_error(trial) == ""


func reset() -> void:
	plan = {"attributes": {}, "training": {}}
	refresh()


## Applies the plan to the hero sheet. Returns "" on success, otherwise the reason.
func confirm() -> String:
	var why := blocked_reason()
	if why == "" and is_empty_plan():
		why = "Nothing to confirm"
	if why == "":
		why = hero().apply_plan(plan)
	if why != "":
		_note = why
		_note_color = UiTokens.WARNING
		refresh()
		return why
	plan = {"attributes": {}, "training": {}}
	var stats := SurvivalFeature.persistent_stats
	if stats != null:
		stats.changed.emit()  # new maxima for the vitals bars (no refill)
	_note = "Points spent. The maxima rose; current health and mana stay as they are."
	_note_color = UiTokens.LEVEL_CHANGED
	refresh()
	confirmed.emit()
	return ""


## Why points cannot be spent right now ("" when they can).
func blocked_reason() -> String:
	var tree := get_tree() if is_inside_tree() else null
	var combat: Node = tree.get_first_node_in_group(&"combat") if tree != null else null
	if combat != null and combat.get("in_combat") == true:
		return "Points can only be spent outside combat."
	return ""


# --- Display --------------------------------------------------------------------------------

func refresh() -> void:
	var h := hero()
	h.sync_level()
	var after := after_sheet()
	var inv_cfg: InventoryConfig = load(Inventory.CONFIG_PATH)
	_level.text = "Hero level %d" % h.level
	_attr_left.text = _left_text(after.unspent_attribute_points(), h.unspent_attribute_points())
	_tp_left.text = _left_text(after.unspent_tp(), h.unspent_tp())
	for id: StringName in _attr_rows:
		var r: Dictionary = _attr_rows[id]
		var n := pending("attr", id)
		r.value.text = HeroStats.fmt(h.attr(id))
		r.after.text = HeroStats.fmt(after.attr(id))
		r.after.add_theme_color_override("font_color", UiTokens.TEXT_ON_IVORY if n == 0 else UiTokens.LEVEL_CHANGED.darkened(0.45))
		r.pending.text = "+%d" % n if n > 0 else "-"
		r.detail.text = "innate %s, allocated %d%s" % [HeroStats.fmt(HeroSheet.INNATE), int(h.allocated.get(id, 0)),
			", +%d from levels" % h.milestone_points() if h.milestone_points() > 0 else ""]
		steppers["attr_%s_minus" % id].disabled = not can_step("attr", id, -1)
		steppers["attr_%s_plus" % id].disabled = not can_step("attr", id, 1)
	for id: StringName in _train_rows:
		var r: Dictionary = _train_rows[id]
		var n := pending("train", id)
		var owned := h.ranks(id)
		r.value.text = "rank %d" % owned
		r.after.text = str(owned + n)
		r.after.add_theme_color_override("font_color", UiTokens.TEXT_ON_IVORY if n == 0 else UiTokens.LEVEL_CHANGED.darkened(0.45))
		r.pending.text = "+%d" % n if n > 0 else "-"
		var next := HeroTraining.rank_cost(id, owned + n + 1)
		r.detail.text = "next rank costs %d TP" % next if next > 0 else "highest rank reached"
		(r.effect as Label).text = HeroTraining.effect_text(id, h.level)
		steppers["train_%s_minus" % id].disabled = not can_step("train", id, -1)
		steppers["train_%s_plus" % id].disabled = not can_step("train", id, 1)
	_before = HeroStats.derived(h, inv_cfg)
	_after = HeroStats.derived(after, inv_cfg)
	for i in _before.size():
		var b: Dictionary = _before[i]
		var a: Dictionary = _after[i]
		var row: Button = table_rows[b.id]
		var changed := not is_equal_approx(float(a.value), float(b.value))
		row.get_meta("now").text = b.text
		row.get_meta("after").text = a.text
		var diff := float(a.value) - float(b.value)
		row.get_meta("change").text = _diff_text(b.id, diff) if changed else ""
		for k in ["after", "change"]:
			(row.get_meta(k) as Label).add_theme_color_override("font_color", UiTokens.LEVEL_CHANGED if changed else UiTokens.TEXT)
		row.add_theme_stylebox_override("normal", HudHeroPage._row_box(UiTokens.LEVEL_CHANGED_ROW if changed else Color(0, 0, 0, 0), false))
	var blocked := blocked_reason()
	confirm_button.disabled = blocked != "" or is_empty_plan()
	reset_button.disabled = is_empty_plan()
	var color := UiTokens.TEXT_DIM
	if blocked != "":
		_status.text = blocked
		color = UiTokens.WARNING
	elif not is_empty_plan():
		_note = ""
		_status.text = "Nothing is applied until you confirm. Leveling up never refills health or mana."
	elif _note != "":
		_status.text = _note
		color = _note_color
	elif h.unspent_attribute_points() + h.unspent_tp() == 0:
		_status.text = "No points to spend. Each level gives 2 attribute points and 2 training points."
	else:
		_status.text = "Use + and - to plan, then Confirm. Nothing is applied before that."
	_status.add_theme_color_override("font_color", color)
	select(selected)


## Changed derived ids (tests).
func changed_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for i in _before.size():
		if not is_equal_approx(float(_after[i].value), float(_before[i].value)):
			out.append(_before[i].id)
	return out


## Shows the breakdown of one derived number as the plan would leave it, with its current value.
func select(id: StringName) -> void:
	selected = id
	for k: StringName in table_rows:
		(table_rows[k] as Button).set_pressed_no_signal(k == id)
	HudHeroPage._clear(_detail)
	var b := _find(_before, id)
	var a := _find(_after, id)
	if a.is_empty():
		return
	var head := HBoxContainer.new()
	_detail.add_child(head)
	var title := Label.new()
	title.text = a.label
	title.theme_type_variation = &"DisplayTitle"
	title.add_theme_font_size_override("font_size", UiTokens.FONT_SECTION)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var total := Label.new()
	var changed := not is_equal_approx(float(a.value), float(b.value))
	total.text = "%s  >  %s" % [b.text, a.text] if changed else a.text
	total.theme_type_variation = &"DisplayTitle"
	total.add_theme_font_size_override("font_size", UiTokens.FONT_SECTION)
	if changed:
		total.add_theme_color_override("font_color", UiTokens.LEVEL_CHANGED)
	head.add_child(total)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", UiTokens.SPACE_L)
	grid.add_theme_constant_override("v_separation", UiTokens.SPACE_XS)
	_detail.add_child(grid)
	var old_parts := {}
	for p: Array in b.parts:
		old_parts[_part_key(p[0])] = p[1]
	for p: Array in a.parts:
		var k := Label.new()
		k.text = p[0]
		k.theme_type_variation = &"DisplayLabel"
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(k)
		var amount := Label.new()
		var key := _part_key(p[0])
		var was: String = old_parts.get(key, "")
		var part_changed: bool = not old_parts.has(key) or was != String(p[1])
		amount.text = p[1] if not part_changed or was == "" else "%s  (was %s)" % [p[1], was]
		amount.theme_type_variation = &"DisplayLabel"
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if part_changed:
			amount.add_theme_color_override("font_color", UiTokens.LEVEL_CHANGED)
		grid.add_child(amount)
	if String(a.result) != "":
		_detail.add_child(HudHeroPage._line(a.result, UiTokens.TEXT_DIM))
	_detail.add_child(HudHeroPage._divider())
	for p: String in a.per_point:
		_detail.add_child(HudHeroPage._line(p, UiTokens.CHAR_PER_POINT))


## The breakdown panel's text (tests).
func detail_text() -> String:
	var out := PackedStringArray()
	_collect(_detail, out)
	return "\n".join(out)


func _collect(n: Node, out: PackedStringArray) -> void:
	for c in n.get_children():
		if c is Label:
			out.append((c as Label).text)
		_collect(c, out)


static func _find(rows: Array[Dictionary], id: StringName) -> Dictionary:
	for r in rows:
		if r.id == id:
			return r
	return {}


## Parts are matched across before/after by their label without the attribute value
## ("Endurance 9" and "Endurance 10" are the same part).
static func _part_key(label: String) -> String:
	var words := label.split(" ")
	if words.size() > 1 and words[-1].is_valid_float():
		words.remove_at(words.size() - 1)
	return " ".join(words)


static func _left_text(after: int, now: int) -> String:
	if after == now:
		return "%d left" % now
	return "%d left  (%d now)" % [after, now]


static func _diff_text(id: StringName, diff: float) -> String:
	if id == &"carry":
		return ("+" if diff >= 0.0 else "-") + CarryLoad.format_lb(absf(diff))
	return HeroStats.signed(diff)


# --- Pieces ---------------------------------------------------------------------------------

## A +/- stepper: the theme's IconButton art with a drawn plus or minus (no glyph art yet).
class StepButton:
	extends Button

	var plus := true

	func _draw() -> void:
		var ink := UiTokens.TEXT_DISABLED if disabled else (UiTokens.GOLD if is_hovered() else UiTokens.TEXT)
		var c := size * 0.5
		var h := minf(size.x, size.y) * UiTokens.LEVEL_STEP_GLYPH
		var w := maxf(2.0, h * 0.4)
		draw_line(c - Vector2(h, 0), c + Vector2(h, 0), ink, w)
		if plus:
			draw_line(c - Vector2(0, h), c + Vector2(0, h), ink, w)


func _budget_line(parent: Control, text: String) -> Label:
	var line := HBoxContainer.new()
	parent.add_child(line)
	var k := HudHeroPage._ink_heading(text)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(k)
	var v := Label.new()
	v.theme_type_variation = &"DisplayInkLabel"
	v.add_theme_font_size_override("font_size", UiTokens.FONT_SECTION)
	line.add_child(v)
	return v


## One stepper row: name and current value, [-] pending [+], and the value after the plan.
func _stepper_row(parent: Control, kind: String, id: StringName, label: String) -> Dictionary:
	var line := HBoxContainer.new()
	line.name = "%s_%s" % [kind, id]
	line.add_theme_constant_override("separation", UiTokens.SPACE_S)
	parent.add_child(line)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.custom_minimum_size.x = UiTokens.LEVEL_NAME_WIDTH
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(names)
	var k := Label.new()
	k.text = label
	k.theme_type_variation = &"DisplayInkLabel"
	names.add_child(k)
	var detail := Label.new()
	detail.theme_type_variation = &"InkDenseLabel"
	names.add_child(detail)
	var value := Label.new()
	value.theme_type_variation = &"DisplayInkLabel"
	value.custom_minimum_size.x = UiTokens.LEVEL_VALUE_WIDTH
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(value)
	var minus := _step_button("-", kind, id, -1, label)
	line.add_child(minus)
	var pend := Label.new()
	pend.theme_type_variation = &"DisplayInkLabel"
	pend.custom_minimum_size.x = UiTokens.LEVEL_PENDING_WIDTH
	pend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pend.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(pend)
	var plus := _step_button("+", kind, id, 1, label)
	line.add_child(plus)
	var arrow := Label.new()
	arrow.text = ">"
	arrow.theme_type_variation = &"InkDenseLabel"
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(arrow)
	var after := Label.new()
	after.theme_type_variation = &"DisplayInkLabel"
	after.custom_minimum_size.x = UiTokens.LEVEL_VALUE_WIDTH * 0.75
	after.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	after.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(after)
	return {"value": value, "pending": pend, "after": after, "detail": detail}


func _step_button(_text: String, kind: String, id: StringName, delta: int, label: String) -> Button:
	var b := StepButton.new()
	b.plus = delta > 0
	b.name = "%s_%s_%s" % [kind, id, "plus" if delta > 0 else "minus"]
	b.theme_type_variation = &"IconButton"
	b.custom_minimum_size = UiTokens.LEVEL_STEP_BUTTON
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = "%s %s" % ["Add one to" if delta > 0 else "Take one back from", label]
	b.pressed.connect(step.bind(kind, id, delta))
	steppers[b.name] = b
	return b


func _table_header() -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 0)
	for c: Array in [["Derived number", UiTokens.LEVEL_TABLE_NAME_WIDTH], ["Now", UiTokens.LEVEL_TABLE_VALUE_WIDTH],
			["After", UiTokens.LEVEL_TABLE_VALUE_WIDTH], ["Change", UiTokens.LEVEL_TABLE_VALUE_WIDTH]]:
		var l := Label.new()
		l.text = c[0]
		l.theme_type_variation = &"DenseLabel"
		l.custom_minimum_size.x = c[1]
		if c[0] != "Derived number":
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(l)
	var pad := Control.new()
	pad.custom_minimum_size.x = UiTokens.SPACE_M
	line.add_child(pad)
	return line


func _table_row(id: StringName) -> Button:
	var b := Button.new()
	b.name = "Row_" + String(id)
	b.toggle_mode = true
	b.button_group = _group
	b.custom_minimum_size = Vector2(UiTokens.LEVEL_TABLE_NAME_WIDTH + 3 * UiTokens.LEVEL_TABLE_VALUE_WIDTH + UiTokens.SPACE_M,
		UiTokens.CHAR_STAT_ROW_HEIGHT)
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_stylebox_override("normal", HudHeroPage._row_box(Color(0, 0, 0, 0), false))
	b.add_theme_stylebox_override("hover", HudHeroPage._row_box(UiTokens.CHAR_ROW_HOVER, false))
	b.add_theme_stylebox_override("pressed", HudHeroPage._row_box(UiTokens.CHAR_ROW_SELECTED, true))
	b.add_theme_stylebox_override("hover_pressed", HudHeroPage._row_box(UiTokens.CHAR_ROW_SELECTED, true))
	b.add_theme_stylebox_override("focus", HudHeroPage._focus_box())
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_right = -UiTokens.SPACE_M
	line.add_theme_constant_override("separation", 0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(line)
	var pad := Control.new()
	pad.custom_minimum_size.x = UiTokens.SPACE_M
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(pad)
	line.add_child(_cell(HeroStats.label_of(id), UiTokens.LEVEL_TABLE_NAME_WIDTH - UiTokens.SPACE_M, false))
	for k in ["now", "after", "change"]:
		var c := _cell("", UiTokens.LEVEL_TABLE_VALUE_WIDTH, true)
		line.add_child(c)
		b.set_meta(k, c)
	b.pressed.connect(select.bind(id))
	b.focus_entered.connect(func() -> void:
		if selected != id:
			select(id))
	return b


static func _cell(text: String, width: float, right: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"DisplayLabel"
	l.custom_minimum_size.x = width
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if right:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l
