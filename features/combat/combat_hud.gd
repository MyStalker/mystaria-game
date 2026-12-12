extends Control
## Tactical HUD (UI pilot skin + combat UI pack 1.1, 1920x1080 layout):
## - top: initiative portraits (hover highlights the combatant and shows its numbers, click centres
##   the camera; never spends actions or ends turns) and a turn banner;
## - bottom centre: the hotbar, one window holding the two action pips plus the separate
##   offensive-attack marker, every action as an icon slot (one small cost pip per action it
##   costs, live label underneath), Cancel, the carried items, and the round End Turn button (also
##   Space). Hovering or selecting an action shows the pips it would spend in their static
##   "preview" look (nothing is spent);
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
## Action symbol per action id (assets/ui/icons/actions).
const ACTION_ICONS := {
	&"quick_attack": "icon_action_quick_attack",
	&"full_attack": "icon_action_full_attack",
	&"dash": "icon_action_dash",
	&"double_dash": "icon_action_double_dash",
	&"half_parry": "icon_action_half_parry",
	&"full_parry": "icon_action_full_parry",
	&"interact": "icon_action_support",
	&"capture": "icon_action_capture",
}
## Width of one action cell (slot plus its live label).
const ACTION_CELL_W := 74.0
const PIP := Vector2(32, 32)
const END_TURN_SIZE := Vector2(96, 96)
const ITEM_SLOT := Vector2(64, 64)
const ITEM_COLUMNS := 4
const LOG_SIZE := Vector2(380, 250)
## Provisional keybinds (exact bindings are under review): action id -> label shown on the button.
var keybinds := { &"end_turn": "Space", &"cancel": "Esc / Right click" }

var feature: Node
var _portraits: HBoxContainer
var _banner: Label
var _hint: Label
var _pips: Control
var _bar: HBoxContainer
var _items: GridContainer
var _items_empty: Label
var _buttons := {}
var _end_turn: TextureButton
var _end_turn_label: Label
var _cancel: UiActionSlot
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
	# Centre the hotbar in the space left of the combat log window.
	bottom.position.x -= (LOG_SIZE.x + 18) * 0.5 - 40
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
	_pips.name = "Pips"
	_pips.custom_minimum_size = Vector2(3 * PIP.x + 20, PIP.y)
	_pips.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.draw.connect(_draw_pips)
	col.add_child(_pips)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_L)
	col.add_child(row)

	_bar = HBoxContainer.new()
	_bar.name = "Actions"
	_bar.add_theme_constant_override("separation", 2)
	row.add_child(_bar)
	for a in ACTION_BAR:
		var cost: int = CAPTURE_DEFAULT_COST if a[0] == &"capture" else Encounter.ACTION_COSTS[a[0]]
		var b := UiActionSlot.new()
		b.name = String(a[0])
		b.icon_id = ACTION_ICONS.get(a[0], "")
		b.cost = cost
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.pressed.connect(_on_action.bind(a[0]))
		var offensive: bool = a[0] in Encounter.OFFENSIVE
		b.mouse_entered.connect(func() -> void:
			_hover_cost = b.cost
			_hover_offensive = offensive)
		b.mouse_exited.connect(func() -> void:
			_hover_cost = 0
			_hover_offensive = false)
		_bar.add_child(_action_cell(b, a[1]))
		_buttons[a[0]] = b
	_cancel = UiActionSlot.new()
	_cancel.name = "cancel"
	_cancel.icon_id = "icon_action_cancel"
	_cancel.cost = 0
	_cancel.focus_mode = Control.FOCUS_NONE
	_cancel.tooltip_text = "Cancel the selected action (%s)" % keybinds[&"cancel"]
	_cancel.pressed.connect(func() -> void: feature.cancel_action())
	_bar.add_child(_action_cell(_cancel, "Cancel"))

	row.add_child(_vertical_divider())
	var items_col := VBoxContainer.new()
	items_col.add_theme_constant_override("separation", 4)
	items_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(items_col)
	_items = GridContainer.new()
	_items.columns = ITEM_COLUMNS
	_items.add_theme_constant_override("h_separation", 6)
	_items.add_theme_constant_override("v_separation", 6)
	items_col.add_child(_items)
	_items_empty = _label("Nothing carried", UiTokens.FONT_DENSE, UiTokens.TEXT_DIM)
	items_col.add_child(_items_empty)

	row.add_child(_vertical_divider())
	var end_col := VBoxContainer.new()
	end_col.add_theme_constant_override("separation", 0)
	end_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(end_col)
	_end_turn = TextureButton.new()
	_end_turn.name = "EndTurn"
	# The round button art already holds the painted hourglass: no icon is drawn over it.
	_end_turn.texture_normal = UiTheme.tex("ui_button_end_turn_normal")
	_end_turn.texture_hover = UiTheme.tex("ui_button_end_turn_hover")
	_end_turn.texture_pressed = UiTheme.tex("ui_button_end_turn_pressed")
	_end_turn.texture_disabled = UiTheme.tex("ui_button_end_turn_disabled")
	_end_turn.texture_focused = UiTheme.tex("ui_button_end_turn_focused")
	_end_turn.ignore_texture_size = true
	_end_turn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_end_turn.custom_minimum_size = END_TURN_SIZE
	_end_turn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_end_turn.focus_mode = Control.FOCUS_NONE
	_end_turn.tooltip_text = "End Turn (%s)" % keybinds[&"end_turn"]
	_end_turn.pressed.connect(func() -> void: feature.end_turn_pressed())
	end_col.add_child(_end_turn)
	_end_turn_label = _label("End Turn (%s)" % keybinds[&"end_turn"], UiTokens.FONT_DENSE - 2, UiTokens.TEXT)
	_end_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_col.add_child(_end_turn_label)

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


## One action: the slot with its live name underneath (the art has no baked text).
func _action_cell(slot: UiActionSlot, text: String) -> Control:
	var cell := VBoxContainer.new()
	cell.custom_minimum_size.x = ACTION_CELL_W
	cell.add_theme_constant_override("separation", 2)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(slot)
	var l := _label(text, UiTokens.FONT_DENSE - 3, UiTokens.TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.name = "Label"
	cell.add_child(l)
	return cell


## The fixed 8x96 divider texture between actions, items and End Turn (never stretched).
func _vertical_divider() -> Control:
	var t := UiTheme.tex("ui_hotbar_divider_vertical")
	if t == null:
		var line := ColorRect.new()
		line.color = Color(UiTokens.GOLD, 0.45)
		line.custom_minimum_size = Vector2(2, 0)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return line
	var r := TextureRect.new()
	r.name = "Divider"
	r.texture = t
	r.stretch_mode = TextureRect.STRETCH_KEEP
	r.custom_minimum_size = Vector2(8, 96)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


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
	# Dice rolls get the small d20 mark; the numbers stay live text.
	var d20 := UiTheme.tex("icon_log_d20")
	if d20 != null and text.contains("d20"):
		_log.add_image(d20, 18, 18)
		_log.add_text(" ")
	_log.add_text(text + "\n")


func log_text() -> String:
	return "\n".join(_log_lines)


func clear_log() -> void:
	_log_lines.clear()
	_log.clear()


func rebuild_portraits() -> void:
	for c in _portraits.get_children():
		_portraits.remove_child(c)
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


## Portrait asset id for a combatant (EnemyDef.portrait; Rascal's own id for the hero).
static func portrait_id_for(c: Combatant) -> String:
	if c.is_player:
		return "portrait_rascal"
	if c.def != null and c.def.portrait != &"":
		return String(c.def.portrait)
	return ""


## One initiative entry: the layered portrait, with the live name and HP under it.
func _portrait(c: Combatant) -> Control:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 0)
	cell.custom_minimum_size.x = 96
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.set_meta(&"combatant", c)
	var b := UiInitiativePortrait.new()
	b.focus_mode = Control.FOCUS_NONE
	b.portrait_id = portrait_id_for(c)
	b.party = c.team == Combatant.PARTY
	b.mouse_entered.connect(func() -> void: feature.highlight_combatant(c))
	b.mouse_exited.connect(func() -> void: feature.highlight_combatant(null))
	b.pressed.connect(func() -> void: feature.focus_combatant(c))
	b.name = "Portrait"
	cell.add_child(b)
	var l := _label("", UiTokens.FONT_DENSE - 2, UiTokens.TEXT)
	l.name = "Info"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(l)
	return cell


func _process(delta: float) -> void:
	_t += delta
	if not visible or feature == null or feature.encounter == null:
		return
	var enc: Encounter = feature.encounter
	var cur := enc.current()
	for cell in _portraits.get_children():
		var c: Combatant = cell.get_meta(&"combatant")
		var p: UiInitiativePortrait = cell.get_node("Portrait")
		p.current = c == cur
		p.badge_state = c.state if c.state != Combatant.State.ACTIVE else -1
		var state_name := "" if c.state == Combatant.State.ACTIVE else \
				" (%s)" % String(Combatant.State.keys()[c.state]).capitalize()
		p.tooltip_text = "%s%s" % [c.display_name, state_name]
		(cell.get_node("Info") as Label).text = "%s\n%d/%d" % [c.display_name.replace("Kobold ", "").capitalize(),
				c.pool.get_hp(), c.pool.get_max_hp()]
	var mine: bool = feature.is_player_turn()
	_banner.text = ("Ambush turn: " if enc.ambush_round else "Round %d: " % enc.round_number) + \
		("your turn" if mine else ("%s's turn" % cur.display_name if cur else ""))
	for a in ACTION_BAR:
		var b: UiActionSlot = _buttons[a[0]]
		var st: Dictionary = feature.action_state(a[0])
		b.disabled = not mine or not st.ok
		b.cost = feature.action_cost(a[0])
		var tip := "%s: %d action%s" % [a[1], b.cost, "" if b.cost == 1 else "s"]
		if a[0] in Encounter.OFFENSIVE:
			tip += " + the offensive attack"
		b.tooltip_text = tip + ("" if st.reason == "" else "\n" + st.reason)
		b.set_pressed_no_signal(feature.selected_action == a[0])
	_cancel.disabled = not mine or feature.selected_action == &""
	_end_turn.disabled = not mine or feature.is_busy()
	_end_turn_label.modulate.a = 0.55 if _end_turn.disabled else 1.0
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


## Pip states [action 1, action 2, offensive], each "full", "preview" or "empty". Preview is the
## static look of a pip the hovered / selected action would spend (nothing is spent).
func pip_states() -> PackedStringArray:
	var out := PackedStringArray(["empty", "empty", "empty"])
	if feature == null or feature.encounter == null:
		return out
	var p: Combatant = feature.encounter.player()
	if p == null:
		return out
	var mine: bool = feature.is_player_turn()
	var left := p.actions_left if mine else 0
	var spend := mini(preview_cost, left) if mine else 0
	for i in 2:
		if i < left:
			out[i] = "preview" if i >= left - spend else "full"
	if mine and not p.offensive_used:
		var sel: StringName = feature.selected_action
		out[2] = "preview" if (sel in Encounter.OFFENSIVE or _hover_offensive) else "full"
	return out


var _hover_offensive := false


## The two action pips (blue diamonds) and the separate offensive marker (red sunburst).
func _draw_pips() -> void:
	var st := pip_states()
	for i in 2:
		_pip("ui_pip_action_" + st[i], Vector2(i * (PIP.x + 2), 0), st[i])
	_pip("ui_pip_offensive_" + st[2], Vector2(2 * (PIP.x + 2) + 16, 0), st[2])


func _pip(id: String, at: Vector2, st: String) -> void:
	var t := UiTheme.tex(id)
	if t != null:
		_pips.draw_texture_rect(t, Rect2(at, PIP), false)
	else:
		_pips.draw_circle(at + PIP * 0.5, 10.0, Color(0.3, 0.3, 0.3) if st == "empty" else UiTokens.GOLD)


func _on_action(id: StringName) -> void:
	feature.select_action(id)
