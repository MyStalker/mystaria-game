extends Control
## Tactical HUD (UI pilot skin, 1920x1080 layout; placeholders where art is still missing):
## - top: initiative portraits (hover highlights the combatant and shows its numbers, click centres
##   the camera; never spends actions or ends turns) and a turn banner;
## - bottom centre: the hotbar, one window holding the two action pips plus the separate
##   offensive-attack marker, every action (two-action commands marked "◆◆"), the carried items,
##   and End Turn (also Space). Hovering or selecting an action makes the pips it would cost sparkle
##   (preview only, nothing is spent);
## - bottom right: the dice / modifier / damage log; right: contextual End Combat.
##
## Items in the hotbar are the carried stacks (pack, then Shimmer). Only items with a combat use
## already in the rules do something (the rope selects Capture); the rest show their tooltip and
## are dimmed. No item rules are invented here.
##
## Extension hooks: ACTION_BAR (order, labels, tabs) and `keybinds` are data so later milestones can
## add tabs, positions and rebinding without rewriting this file.

## [action id, label, tab]. Costs come from Encounter.ACTION_COSTS.
const ACTION_BAR := [
	[&"quick_attack", "Quick Attack", &"attack"],
	[&"full_attack", "Full Attack", &"attack"],
	[&"dash", "Dash", &"move"],
	[&"double_dash", "Double Dash", &"move"],
	[&"half_parry", "Half Parry", &"defend"],
	[&"full_parry", "Full Parry", &"defend"],
	[&"interact", "Support", &"other"],
	[&"capture", "Capture", &"other"],
]
## Default capture cost shown on the button: the rope comes out of the ordinary pack (1) + tie (1).
const CAPTURE_DEFAULT_COST := 2
## Items with a combat use in the current rules: item id -> the action they select.
const ITEM_ACTIONS := { &"rope": &"capture" }
const ACTION_SIZE := Vector2(122, 50)
const ITEM_SLOT := Vector2(64, 64)
const ITEM_COLUMNS := 4
const LOG_SIZE := Vector2(420, 250)
## Provisional keybinds (exact bindings are under review): action id -> label shown on the button.
var keybinds := { &"end_turn": "Space", &"cancel": "Esc / Right click" }

var feature: Node
var _portraits: HBoxContainer
var _banner: Label
var _hint: Label
var _pips: Control
var _bar: GridContainer
var _items: GridContainer
var _items_empty: Label
var _buttons := {}
var _end_turn: Button
var _end_combat: Button
var _log: RichTextLabel
var _inspect: Label
var _log_lines: PackedStringArray = []
var _item_key := ""
## Item slots in the hotbar (UiItemSlot), exposed for tests.
var item_slots: Array[UiItemSlot] = []
var preview_cost := 0
var _hover_cost := 0
var _t := 0.0


func _init() -> void:
	name = "CombatHud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.position.y = 12
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 6)
	add_child(top)
	_portraits = HBoxContainer.new()
	_portraits.alignment = BoxContainer.ALIGNMENT_CENTER
	_portraits.add_theme_constant_override("separation", 6)
	top.add_child(_portraits)
	_banner = _label("", 26, UiTokens.GOLD)
	_banner.add_theme_font_override("font", UiTheme.heading_font())
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_banner)
	_inspect = _label("", 18, UiTokens.TEXT)
	_inspect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_inspect)

	# Bottom centre: hint, then the hotbar window.
	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.position.y -= 18
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_constant_override("separation", 8)
	add_child(bottom)
	_hint = _label("", 20, UiTokens.QUEST)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(_hint)
	var hotbar := UiFrame.new(true)
	hotbar.name = "Hotbar"
	hotbar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bottom.add_child(hotbar)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	hotbar.add_child(col)
	_pips = Control.new()
	_pips.custom_minimum_size = Vector2(180, 36)
	_pips.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.draw.connect(_draw_pips)
	col.add_child(_pips)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_L)
	col.add_child(row)

	_bar = GridContainer.new()
	_bar.columns = 4
	_bar.add_theme_constant_override("h_separation", 10)
	_bar.add_theme_constant_override("v_separation", 10)
	row.add_child(_bar)
	for a in ACTION_BAR:
		var cost: int = CAPTURE_DEFAULT_COST if a[0] == &"capture" else Encounter.ACTION_COSTS[a[0]]
		var b := Button.new()
		b.text = a[1] + ("  ◆◆" if cost == 2 else "  ◆")
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.custom_minimum_size = ACTION_SIZE
		b.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE)
		b.pressed.connect(_on_action.bind(a[0]))
		b.mouse_entered.connect(func() -> void: _hover_cost = cost)
		b.mouse_exited.connect(func() -> void: _hover_cost = 0)
		_bar.add_child(b)
		_buttons[a[0]] = b

	row.add_child(_vertical_divider())
	var items_col := VBoxContainer.new()
	items_col.add_theme_constant_override("separation", 4)
	row.add_child(items_col)
	var items_title := _label("Items", UiTokens.FONT_DENSE, UiTokens.TEXT_DIM)
	items_col.add_child(items_title)
	_items = GridContainer.new()
	_items.columns = ITEM_COLUMNS
	_items.add_theme_constant_override("h_separation", 6)
	_items.add_theme_constant_override("v_separation", 6)
	items_col.add_child(_items)
	_items_empty = _label("Nothing carried", UiTokens.FONT_DENSE, UiTokens.TEXT_DIM)
	items_col.add_child(_items_empty)

	row.add_child(_vertical_divider())
	_end_turn = Button.new()
	_end_turn.text = "End Turn\n(%s)" % keybinds[&"end_turn"]
	_end_turn.focus_mode = Control.FOCUS_NONE
	_end_turn.custom_minimum_size = Vector2(150, 114)
	_end_turn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_end_turn.pressed.connect(func() -> void: feature.end_turn_pressed())
	row.add_child(_end_turn)

	# Bottom right: the combat log window.
	var log_panel := UiFrame.new(true)
	log_panel.name = "CombatLog"
	log_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	log_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	log_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	log_panel.offset_left = -LOG_SIZE.x - 18
	log_panel.offset_top = -LOG_SIZE.y - 18
	log_panel.offset_right = -18
	log_panel.offset_bottom = -18
	log_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(log_panel)
	var log_col := VBoxContainer.new()
	log_col.add_theme_constant_override("separation", 4)
	log_panel.add_child(log_col)
	var log_title := Label.new()
	log_title.text = "Combat log"
	log_title.theme_type_variation = &"SectionLabel"
	log_col.add_child(log_title)
	_log = RichTextLabel.new()
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", UiTokens.FONT_DENSE)
	_log.add_theme_color_override("default_color", UiTokens.TEXT)
	_log.mouse_filter = Control.MOUSE_FILTER_PASS
	log_col.add_child(_log)

	_end_combat = Button.new()
	_end_combat.text = "End Combat"
	_end_combat.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_end_combat.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_end_combat.position.x -= 28
	_end_combat.custom_minimum_size = Vector2(190, 56)
	_end_combat.focus_mode = Control.FOCUS_NONE
	_end_combat.visible = false
	_end_combat.pressed.connect(func() -> void: feature.end_combat_pressed())
	add_child(_end_combat)


func _vertical_divider() -> Control:
	var line := ColorRect.new()
	line.color = Color(UiTokens.GOLD, 0.45)
	line.custom_minimum_size = Vector2(2, 0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


## Rebuilds the item slots when the carried stacks change.
func _refresh_items() -> void:
	var ctx: WorldContext = feature.context if feature != null else null
	if ctx == null or ctx.inventory == null:
		return
	var stacks: Array = []
	for st in ctx.inventory.slots:
		if st != null:
			stacks.append([st, UiItemSlot.Kind.PACK])
	if ctx.inventory.shimmer != null:
		for st in ctx.inventory.shimmer.slots:
			if st != null:
				stacks.append([st, UiItemSlot.Kind.SHIMMER])
	var key := ""
	for e in stacks:
		key += "%s:%d:%d;" % [e[0].item.id, e[0].qty, e[1]]
	if key == _item_key:
		return
	_item_key = key
	for c in _items.get_children():
		_items.remove_child(c)
		c.queue_free()
	item_slots.clear()
	for e in stacks:
		var slot := UiItemSlot.new()
		slot.custom_minimum_size = ITEM_SLOT
		slot.kind = e[1]
		slot.show_stack(e[0])
		slot.focus_mode = Control.FOCUS_NONE
		var id: StringName = e[0].item.id
		var from := "From the Shimmer: taking it out is free." if e[1] == UiItemSlot.Kind.SHIMMER \
				else "From the pack: taking it out costs 1 action."
		if ITEM_ACTIONS.has(id):
			slot.pressed.connect(_on_action.bind(ITEM_ACTIONS[id]))
			slot.tooltip_text += "\n%s\nSelects %s." % [from, String(ITEM_ACTIONS[id]).capitalize()]
		else:
			slot.modulate = Color(1, 1, 1, 0.55)
			slot.tooltip_text += "\n%s\nNo combat use yet." % from
		_items.add_child(slot)
		item_slots.append(slot)
	_items_empty.visible = stacks.is_empty()


func _label(t: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func add_log(text: String) -> void:
	_log_lines.append(text)
	_log.append_text(text + "\n")


func log_text() -> String:
	return "\n".join(_log_lines)


func clear_log() -> void:
	_log_lines.clear()
	_log.clear()


func rebuild_portraits() -> void:
	for c in _portraits.get_children():
		c.queue_free()
	var enc: Encounter = feature.encounter
	if enc == null:
		return
	for c in enc.order:
		_portraits.add_child(_portrait(c))
	# Joined combatants waiting for the next round.
	for c in enc.combatants:
		if not enc.order.has(c) and c.state != Combatant.State.DEAD:
			var p := _portrait(c)
			p.modulate.a = 0.55
			_portraits.add_child(p)


func _portrait(c: Combatant) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(112, 60)
	b.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE)
	b.set_meta(&"combatant", c)
	b.mouse_entered.connect(func() -> void: feature.highlight_combatant(c))
	b.mouse_exited.connect(func() -> void: feature.highlight_combatant(null))
	b.pressed.connect(func() -> void: feature.focus_combatant(c))
	# Placeholder portrait card until initiative portrait art exists (72x72 per the asset spec).
	var sb := StyleBoxFlat.new()
	sb.bg_color = (UiTokens.INDIGO if c.team == Combatant.PARTY else Color("5a2630"))
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(2)
	sb.border_color = Color(0, 0, 0, 0)
	sb.set_content_margin_all(6)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	return b


func _process(delta: float) -> void:
	_t += delta
	if not visible or feature == null or feature.encounter == null:
		return
	var enc: Encounter = feature.encounter
	var cur := enc.current()
	for b in _portraits.get_children():
		var c: Combatant = b.get_meta(&"combatant")
		var status := ""
		match c.state:
			Combatant.State.INCAPACITATED: status = " ↓"
			Combatant.State.DEAD: status = " ✕"
			Combatant.State.KNOCKED_OUT: status = " KO"
			Combatant.State.CAPTURED: status = " ⛓"
		b.text = "%s%s\n%d/%d" % [c.display_name.replace("Kobold ", ""), status, c.pool.get_hp(), c.pool.get_max_hp()]
		var sb: StyleBoxFlat = b.get_theme_stylebox("normal")
		sb.border_color = UiTokens.GOLD if c == cur else Color(UiTokens.MIST, 0.25)
	var mine: bool = feature.is_player_turn()
	_banner.text = ("Ambush turn: " if enc.ambush_round else "Round %d: " % enc.round_number) + \
		("your turn" if mine else ("%s's turn" % cur.display_name if cur else ""))
	for id in _buttons:
		var b: Button = _buttons[id]
		var st: Dictionary = feature.action_state(id)
		b.disabled = not mine or not st.ok
		b.tooltip_text = st.reason
		b.set_pressed_no_signal(feature.selected_action == id)
	_end_turn.disabled = not mine or feature.is_busy()
	_refresh_items()
	_end_combat.visible = feature.can_end_combat()
	_hint.text = feature.hint_text()
	var hl: Combatant = feature.highlighted
	_inspect.text = "" if hl == null else "%s  L%d  HP %d/%d  AR %d  AP %d  Attack %+d  Agility %d  Move %d%s" % [
		hl.display_name, hl.def.level if hl.def else feature.hero.level, hl.pool.get_hp(), hl.pool.get_max_hp(),
		hl.armor, hl.ap, hl.attack_bonus, hl.agility, hl.move_tiles,
		("  XP %d" % hl.xp) if hl.xp > 0 else ""]
	preview_cost = _hover_cost if _hover_cost > 0 else (feature.action_cost(feature.selected_action) if feature.selected_action != &"" else 0)
	_pips.queue_redraw()


func _draw_pips() -> void:
	if feature == null or feature.encounter == null:
		return
	var p: Combatant = feature.encounter.player()
	if p == null:
		return
	var mine: bool = feature.is_player_turn()
	var left := p.actions_left if mine else 0
	var spend := mini(preview_cost, left) if mine else 0
	for i in 2:
		var centre := Vector2(40 + i * 42, 18)
		var avail := i < left
		var sparkle := avail and i >= left - spend
		var col := Color("ffcf5a") if avail else Color(0.3, 0.3, 0.3)
		if sparkle:
			var k := 0.5 + 0.5 * sin(_t * 10.0)
			col = col.lerp(Color.WHITE, k)
			_pips.draw_circle(centre, 18 + 3 * k, Color(1, 1, 1, 0.25))
		_pips.draw_circle(centre, 13, col)
		_pips.draw_arc(centre, 13, 0, TAU, 24, UiTokens.INK, 2.0, true)
	# Separate offensive-attack marker (diamond).
	var dc := Vector2(146, 18)
	var off_avail := mine and not p.offensive_used
	var pts := PackedVector2Array([dc + Vector2(0, -15), dc + Vector2(15, 0), dc + Vector2(0, 15), dc + Vector2(-15, 0)])
	var oc := Color("ff6a5a") if off_avail else Color(0.3, 0.3, 0.3)
	if off_avail and feature.selected_action in Encounter.OFFENSIVE:
		oc = oc.lerp(Color.WHITE, 0.5 + 0.5 * sin(_t * 10.0))
	_pips.draw_colored_polygon(pts, oc)


func _on_action(id: StringName) -> void:
	feature.select_action(id)
