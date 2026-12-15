class_name HudHotbar
extends VBoxContainer
## The one hotbar (Baldur's Gate 3 style) for the overworld and for tactical combat, at the bottom
## centre of the screen, built for the 1920x1080 base:
##
##   [In hand: main | off]  [tabs ............ pips  Keys]  [Cancel | End Turn]
##                          [ 12 slots                    ]
##                          [ 12 slots                    ]
##
## - Out of combat the Tools tab is the overworld equipment: every carried tool has a slot, the
##   one in hand outlined in gold (pressing it takes it in hand). When combat starts that tab
##   closes and the Combat tab opens with every action, the action pips, Cancel and End Turn;
##   when combat ends it switches back. Wakecraft is in both and empty until spells exist. Tabs
##   are data (HotbarLayout.TABS).
## - Anything can be rearranged by dragging it to another slot (it swaps). Usable items
##   (potions, food, rope, supports) dragged in from the pack become item buttons that reuse the
##   item's art; dragging an item button off the bar removes it. In combat, using an item that is
##   not in the Shimmer (or on the bandolier) costs one more action: a grey pip marks it.
## - Keys belong to slots by position (BG3): 1-9 and 0 on the top row by default, End Turn on
##   Space. The Keys menu has Rebind keys (closes the menu, then point at any button and press a
##   key to add it; a button can have several; Esc clears the pointed-at button's keys; Esc
##   with nothing pointed at, or Done, leaves), Reset keys and Reset layout. A key on two
##   buttons is allowed but warned about: orange key plate, a warning in rebind mode, and a hint
##   when it is pressed.
## - Every button has a full tooltip: what it does, its cost, why it is unavailable, its keys.
##
## Layout and keys live in HotbarState (they survive maps and restarts).

signal rebind_mode_changed(on: bool)

const SLOT := Vector2(60, 60)
const HAND_MAIN := Vector2(76, 76)
const HAND_OFF := Vector2(64, 64)
const PIP := Vector2(30, 30)
const END_TURN_SIZE := Vector2(88, 88)

## Name, cost note and what it does, per combat action id.
const ACTION_INFO := {
	&"quick_attack": ["Quick Attack", "A fast strike at an enemy in reach (or a shot with a bow) at -2 Attack. Uses your one attack this turn."],
	&"full_attack": ["Full Attack", "A committed strike at an enemy in reach with your full Attack bonus. Uses your one attack this turn."],
	&"dash": ["Dash", "Adds another stretch of movement this turn. Acts at once."],
	&"double_dash": ["Double Dash", "Spends both actions on movement: the longest move you can make in a turn. Acts at once."],
	&"half_parry": ["Half Parry", "Get ready to parry: +2 to your defense against the next attack on you, or by the enemy you pick. Needs a melee weapon."],
	&"full_parry": ["Full Parry", "A full guard: +4 to your defense against the next attack on you, or by the enemy you pick. Needs a melee weapon."],
	&"interact": ["Support", "Put up, take down or break a wooden support next to you. A load-bearing support asks first."],
	&"capture": ["Capture", "Tie up an incapacitated enemy next to you with a rope, so she follows you to Dame Vespera."],
}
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

var context: WorldContext
var layout: HotbarLayout
var keybinds: Keybinds
## HotbarLayout.OVERWORLD or HotbarLayout.COMBAT.
var mode: StringName = HotbarLayout.OVERWORLD
## The combat feature while a fight is on (null otherwise).
var combat: Node
## Tab showing per mode.
var active_tab := {}
var rebind_mode := false
## Pips: actions the hovered action would cost, and whether it is an attack.
var hover_cost := 0
var hover_offensive := false
## Exposed for tests.
var slots: Array[UiHotbarSlot] = []
var tab_buttons := {}
var main_hand: UiItemSlot
var off_hand: UiItemSlot
var cancel_button: UiActionSlot
var end_turn_button: TextureButton
var menu_button: Button
## Flow Mode's fixed, hideable button (toggle only until the N05 settings exist).
var flow_button: Button
var menu: UiFrame
var banner: UiFrame
var frame: UiFrame
## Flow Mode settings (N05): opened by the Flow Mode button, by holding the Flow Mode key
## (flow_mode input action), or from the Keys menu.
var flow_panel: FlowModePanel

var _message: Label
var _tabs: HBoxContainer
var _pips: Control
var _combat_col: VBoxContainer
var _combat_divider: Control
var _end_turn_label: Label
var _banner_status: Label
var _banner_conflicts: Label
var _hover_target: StringName = &""
var _tabs_for_mode: StringName = &""
var _last_note := ""
## Flow Mode key: held now, for how long, and whether this hold already opened the settings.
var _flow_key_down := false
var _flow_key_time := 0.0
var _flow_hold_opened := false


func _init() -> void:
	name = "Hotbar"
	layout = HotbarState.layout()
	keybinds = HotbarState.keybinds()
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)
	active_tab = { HotbarLayout.OVERWORLD: HotbarLayout.default_tab(HotbarLayout.OVERWORLD),
		HotbarLayout.COMBAT: HotbarLayout.default_tab(HotbarLayout.COMBAT) }

	_message = _label("", 20, UiTokens.QUEST)
	_message.name = "Message"
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.visible = false
	add_child(_message)

	frame = UiFrame.new(true)
	frame.name = "Frame"
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(frame)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", UiTokens.SPACE_M)
	frame.add_child(body)

	body.add_child(_build_hands())
	body.add_child(_divider())

	var centre := VBoxContainer.new()
	centre.add_theme_constant_override("separation", 6)
	body.add_child(centre)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	centre.add_child(top)
	_tabs = HBoxContainer.new()
	_tabs.name = "Tabs"
	_tabs.add_theme_constant_override("separation", 4)
	top.add_child(_tabs)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gap)
	_pips = Control.new()
	_pips.name = "Pips"
	_pips.custom_minimum_size = Vector2(3 * PIP.x + 20, PIP.y)
	_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.draw.connect(_draw_pips)
	top.add_child(_pips)
	flow_button = Button.new()
	flow_button.name = "FlowModeButton"
	flow_button.theme_type_variation = &"SecondaryButton"
	flow_button.custom_minimum_size = UiTokens.FLOW_BUTTON
	flow_button.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE)
	flow_button.focus_mode = Control.FOCUS_NONE
	flow_button.pressed.connect(toggle_flow_panel)
	top.add_child(flow_button)
	FlowMode.state().changed.connect(_sync_flow_button)
	_sync_flow_button()
	menu_button = Button.new()
	menu_button.name = "KeysButton"
	menu_button.text = "Keys"
	menu_button.theme_type_variation = &"SecondaryButton"
	menu_button.custom_minimum_size = Vector2(96, 38)
	menu_button.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE)
	menu_button.focus_mode = Control.FOCUS_NONE
	menu_button.tooltip_text = "Hotbar menu\nRebind keys, reset keys or reset the layout."
	var rebind_icon := UiTheme.tex("icon_rebind")
	if rebind_icon != null:
		menu_button.icon = rebind_icon
		menu_button.expand_icon = true
	menu_button.pressed.connect(toggle_menu)
	top.add_child(menu_button)

	var grid := GridContainer.new()
	grid.name = "Slots"
	grid.columns = HotbarLayout.COLUMNS
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	centre.add_child(grid)
	for i in HotbarLayout.SIZE:
		var s := UiHotbarSlot.new()
		s.name = "Slot%d" % i
		s.hotbar = self
		s.index = i
		s.custom_minimum_size = SLOT
		s.focus_mode = Control.FOCUS_NONE
		s.toggle_mode = true
		s.cost = 0
		var mark := OffensiveMark.new()
		s.add_child(mark)
		s.pressed.connect(_on_slot_pressed.bind(i))
		s.mouse_entered.connect(_on_slot_hover.bind(i, true))
		s.mouse_exited.connect(_on_slot_hover.bind(i, false))
		grid.add_child(s)
		slots.append(s)

	_combat_divider = _divider()
	body.add_child(_combat_divider)
	_combat_col = VBoxContainer.new()
	_combat_col.name = "CombatButtons"
	_combat_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_combat_col.add_theme_constant_override("separation", 2)
	body.add_child(_combat_col)
	cancel_button = UiActionSlot.new()
	cancel_button.name = "Cancel"
	cancel_button.icon_id = "icon_action_cancel"
	cancel_button.cost = 0
	cancel_button.custom_minimum_size = Vector2(52, 52)
	cancel_button.focus_mode = Control.FOCUS_NONE
	cancel_button.pressed.connect(func() -> void:
		if combat != null:
			combat.cancel_action())
	_combat_col.add_child(cancel_button)
	end_turn_button = TextureButton.new()
	end_turn_button.name = "EndTurn"
	end_turn_button.texture_normal = UiTheme.tex("ui_button_end_turn_normal")
	end_turn_button.texture_hover = UiTheme.tex("ui_button_end_turn_hover")
	end_turn_button.texture_pressed = UiTheme.tex("ui_button_end_turn_pressed")
	end_turn_button.texture_disabled = UiTheme.tex("ui_button_end_turn_disabled")
	end_turn_button.texture_focused = UiTheme.tex("ui_button_end_turn_focused")
	end_turn_button.ignore_texture_size = true
	end_turn_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	end_turn_button.custom_minimum_size = END_TURN_SIZE
	end_turn_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	end_turn_button.focus_mode = Control.FOCUS_NONE
	end_turn_button.pressed.connect(func() -> void:
		if combat != null and not rebind_mode:
			combat.end_turn_pressed())
	end_turn_button.mouse_entered.connect(func() -> void: _hover_target = &"end_turn")
	end_turn_button.mouse_exited.connect(func() -> void:
		if _hover_target == &"end_turn":
			_hover_target = &"")
	_combat_col.add_child(end_turn_button)
	_end_turn_label = _label("End Turn", UiTokens.FONT_DENSE - 2, UiTokens.TEXT)
	_end_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combat_col.add_child(_end_turn_label)

	_build_menu()
	_build_banner()
	flow_panel = FlowModePanel.new()
	flow_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_apply_mode()


## Adds the menu and the rebind banner to `root` (the HUD's native 1080p layer).
func attach_overlays(root: Control) -> void:
	root.add_child(menu)
	root.add_child(banner)
	root.add_child(flow_panel)


# --- Building ---------------------------------------------------------------------------------

func _build_hands() -> Control:
	var col := VBoxContainer.new()
	col.name = "Hands"
	col.add_theme_constant_override("separation", 4)
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := _label("In hand", UiTokens.FONT_DENSE, UiTokens.TEXT_DIM)
	title.add_theme_font_override("font", UiTheme.display_font())
	col.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	main_hand = UiItemSlot.new()
	main_hand.name = "MainHand"
	main_hand.custom_minimum_size = HAND_MAIN
	main_hand.empty_label = "Main hand"
	main_hand.focus_mode = Control.FOCUS_NONE
	main_hand.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(main_hand)
	off_hand = UiItemSlot.new()
	off_hand.name = "OffHand"
	off_hand.custom_minimum_size = HAND_OFF
	off_hand.empty_label = "Off hand"
	off_hand.focus_mode = Control.FOCUS_NONE
	off_hand.size_flags_vertical = Control.SIZE_SHRINK_END
	off_hand.hint_lines = PackedStringArray(["Nothing can go in the off hand yet."])
	row.add_child(off_hand)
	return col


func _build_menu() -> void:
	menu = UiFrame.new(true)
	menu.name = "HotbarMenu"
	menu.visible = false
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_S)
	menu.add_child(col)
	var title := Label.new()
	title.text = "Hotbar"
	title.theme_type_variation = &"SectionLabel"
	col.add_child(title)
	for spec in [["Rebind keys", "RebindButton", start_rebind],
			["Reset keys", "ResetKeysButton", reset_keys],
			["Reset layout", "ResetLayoutButton", reset_layout],
			["Flow Mode settings", "FlowSettingsButton", func() -> void:
				close_menu()
				open_flow_panel()],
			["Close", "CloseButton", close_menu]]:
		var b := Button.new()
		b.text = spec[0]
		b.name = spec[1]
		b.custom_minimum_size = Vector2(240, 48)
		b.focus_mode = Control.FOCUS_NONE
		if spec[0] == "Close":
			b.theme_type_variation = &"SecondaryButton"
		b.pressed.connect(spec[2])
		col.add_child(b)


func _build_banner() -> void:
	banner = UiFrame.new(true)
	banner.name = "RebindBanner"
	banner.visible = false
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.position.y = 150
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_L)
	banner.add_child(row)
	var icon := UiTheme.tex("icon_rebind")
	if icon != null:
		var r := TextureRect.new()
		r.texture = icon
		r.custom_minimum_size = Vector2(48, 48)
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(r)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	var title := _label("Rebind keys", UiTokens.FONT_SECTION, UiTokens.GOLD)
	title.add_theme_font_override("font", UiTheme.display_font())
	col.add_child(title)
	col.add_child(_label("Point at any hotbar button and press a key to add it. A button can have several keys.\nEsc clears the keys of the button you point at. Esc with nothing pointed at, or Done, finishes.",
			UiTokens.FONT_DENSE, UiTokens.TEXT))
	_banner_status = _label("", UiTokens.FONT_DENSE, UiTokens.QUEST)
	_banner_status.name = "Status"
	col.add_child(_banner_status)
	_banner_conflicts = _label("", UiTokens.FONT_DENSE, UiTokens.WARNING)
	_banner_conflicts.name = "Conflicts"
	col.add_child(_banner_conflicts)
	var done := Button.new()
	done.name = "DoneButton"
	done.text = "Done"
	done.custom_minimum_size = Vector2(140, 48)
	done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	done.focus_mode = Control.FOCUS_NONE
	done.pressed.connect(stop_rebind)
	row.add_child(done)


func _divider() -> Control:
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


func _label(t: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# --- Modes and tabs ---------------------------------------------------------------------------

## Combat starts: the Tools tab closes, the Combat tab opens with Cancel, End Turn and the pips.
func enter_combat(feature: Node) -> void:
	combat = feature
	mode = HotbarLayout.COMBAT
	active_tab[mode] = HotbarLayout.default_tab(mode)
	_apply_mode()


func exit_combat() -> void:
	combat = null
	mode = HotbarLayout.OVERWORLD
	hover_cost = 0
	hover_offensive = false
	set_message("")
	_apply_mode()


func in_combat_mode() -> bool:
	return mode == HotbarLayout.COMBAT


func current_tab() -> StringName:
	return active_tab.get(mode, HotbarLayout.default_tab(mode))


func select_tab(tab: StringName) -> void:
	if HotbarLayout.tabs_for(mode).any(func(t: Dictionary) -> bool: return t.id == tab):
		active_tab[mode] = tab
		_sync_tab_buttons()


func _apply_mode() -> void:
	var fighting := in_combat_mode()
	_combat_col.visible = fighting
	_combat_divider.visible = fighting
	_pips.visible = fighting
	if _tabs_for_mode != mode:
		_tabs_for_mode = mode
		for c in _tabs.get_children():
			_tabs.remove_child(c)
			c.queue_free()
		tab_buttons.clear()
		var group := ButtonGroup.new()
		for t in HotbarLayout.tabs_for(mode):
			var b := Button.new()
			b.name = "Tab_%s" % t.id
			b.text = t.label
			b.theme_type_variation = &"TabButton"
			b.toggle_mode = true
			b.button_group = group
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(150, 40)
			b.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE)
			b.tooltip_text = "%s\n%s" % [t.label, _tab_blurb(t.id)]
			var icon := UiTheme.tex(t.icon)
			if icon != null:
				b.icon = icon
				b.expand_icon = true
			var id: StringName = t.id
			b.pressed.connect(func() -> void: select_tab(id))
			_tabs.add_child(b)
			tab_buttons[t.id] = b
	_sync_tab_buttons()
	refresh()


func _tab_blurb(tab: StringName) -> String:
	match tab:
		&"tools":
			return "Your overworld equipment: every tool you carry, and any items you drag here."
		&"combat":
			return "Every combat action. Drag them to rearrange; drag potions and food here from the pack."
		&"wakecraft":
			return "Wakecraft abilities go here once Rascal learns them."
	return ""


func _sync_tab_buttons() -> void:
	for id in tab_buttons:
		tab_buttons[id].set_pressed_no_signal(id == current_tab())


# --- Each frame -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_tick_flow_key(delta)
	refresh()


func refresh() -> void:
	if context == null or context.tools == null:
		return
	var ids: Array = []
	for t in context.tools.tools:
		ids.append(t.def.id)
	layout.sync_tools(ids)
	var tab := current_tab()
	for i in slots.size():
		_show_slot(slots[i], layout.get_entry(tab, i))
	_refresh_hands()
	if in_combat_mode():
		_refresh_combat()
	_pips.queue_redraw()


func _show_slot(s: UiHotbarSlot, e: Variant) -> void:
	var target := Keybinds.slot_target(s.index)
	s.key_text = keybinds.short_label(target)
	s.key_conflict = keybinds.has_conflict(target)
	s.rebind_mode = rebind_mode
	var mark := s.get_node_or_null(^"OffensiveMark") as OffensiveMark
	if mark != null:
		mark.visible = e != null and e.kind == &"action" and e.id in Encounter.OFFENSIVE
	if e == null or (e.kind == &"item" and not Defs.has_item(e.id)):
		s.kind = &""
		s.item = null
		s.tool = null
		s.icon_id = ""
		s.cost = 0
		s.disabled = false
		s.set_pressed_no_signal(false)
		s.tooltip_text = _empty_tooltip(s.index)
		return
	s.kind = e.kind
	match e.kind:
		&"action":
			s.item = null
			s.tool = null
			s.icon_id = ACTION_ICONS.get(e.id, "")
			s.cost = combat.action_cost(e.id) if combat != null else int(Encounter.ACTION_COSTS.get(e.id, 1))
			var st: Dictionary = combat.action_state(e.id) if combat != null else { "ok": false, "reason": "Only in combat" }
			s.disabled = not st.ok and not rebind_mode
			s.set_pressed_no_signal(combat != null and combat.selected_action == e.id)
			s.in_hand = false
			s.tooltip_text = _action_tooltip(s.index, e.id, s.cost, st)
		&"tool":
			var tool := _tool_for_slot(s.index)
			s.tool = tool
			s.item = tool.def if tool != null else Defs.item(e.id)
			s.icon_id = ""
			s.cost = 0
			s.in_hand = tool != null and context.tools.selected() == tool
			s.disabled = in_combat_mode() and not rebind_mode
			s.set_pressed_no_signal(false)
			s.tooltip_text = _tool_tooltip(s.index, tool)
		&"item":
			var item := Defs.item(e.id)
			s.item = item
			s.tool = null
			s.icon_id = ""
			s.cost = 0
			s.in_hand = false
			s.count = HotbarItems.total(context.inventory, item)
			var quick := HotbarItems.quick_access(context.inventory, item)
			s.from_shimmer = quick
			s.retrieval = not quick and s.count > 0
			s.disabled = in_combat_mode() and not rebind_mode and (combat == null or not combat.is_player_turn())
			s.set_pressed_no_signal(false)
			s.tooltip_text = _item_tooltip(s.index, item, s.count, quick)


## The belt tool a Tools slot stands for (the n-th of its kind for duplicates).
func _tool_for_slot(index: int) -> ToolInstance:
	var e: Variant = layout.get_entry(current_tab(), index)
	if e == null or e.kind != &"tool" or context == null:
		return null
	var nth := 0
	var p := layout.page(current_tab())
	for i in index:
		if p[i] != null and p[i].kind == &"tool" and p[i].id == e.id:
			nth += 1
	for t in context.tools.tools:
		if t.def.id == e.id:
			if nth == 0:
				return t
			nth -= 1
	return null


func _refresh_hands() -> void:
	var held := context.tools.selected()
	if held == null:
		main_hand.show_stack(null)
		main_hand.hint_lines = PackedStringArray(["Empty-handed. Pick a tool on the Tools tab."])
	else:
		main_hand.show_stack({ "item": held.def, "qty": 1,
				"grade": InventoryFeature.grade_letter({ "item": held.def, "tool": held }) })
		var lines := PackedStringArray(["In Rascal's main hand."])
		if held.def.max_durability > 0 and held.def.tool_type == ToolDef.ToolType.PICKAXE:
			lines.append("Durability %d / %d" % [held.durability, held.def.max_durability])
		main_hand.hint_lines = lines
	main_hand.equipped = held != null


func _refresh_combat() -> void:
	var mine: bool = combat != null and combat.is_player_turn()
	cancel_button.disabled = not mine or combat.selected_action == &""
	cancel_button.tooltip_text = "Cancel\nDrop the selected action without spending anything.\n» Esc or right click"
	end_turn_button.disabled = (not mine or combat.is_busy()) and not rebind_mode
	var keys := keybinds.full_label(&"end_turn")
	_end_turn_label.text = "End Turn" + (" (%s)" % keys if keys != "" else "")
	_end_turn_label.modulate.a = 0.55 if end_turn_button.disabled else 1.0
	end_turn_button.tooltip_text = "End Turn\nFinish Rascal's turn; unused actions are lost.\n» %s" % (
			"Key: " + keys if keys != "" else "No key: use Rebind keys in the Keys menu")


# --- Tooltips ---------------------------------------------------------------------------------

func _key_line(index: int) -> String:
	var keys := keybinds.full_label(Keybinds.slot_target(index))
	var line := "» Key: %s" % keys if keys != "" else "» No key (Keys menu > Rebind keys)"
	if keybinds.has_conflict(Keybinds.slot_target(index)):
		line += "  (also on another button!)"
	return line


func _empty_tooltip(index: int) -> String:
	return "Empty slot\nDrag an action here to move it, or a potion, food or rope from the pack to make an item button.\n%s" % _key_line(index)


func _action_tooltip(index: int, id: StringName, cost: int, st: Dictionary) -> String:
	var info: Array = ACTION_INFO.get(id, [String(id).capitalize(), ""])
	var lines := PackedStringArray([info[0]])
	var cost_text := "Costs %d action%s" % [cost, "" if cost == 1 else "s"]
	if id in Encounter.OFFENSIVE:
		cost_text += " and your attack for the turn"
	if id == Encounter.CAPTURE and context != null and Defs.has_item(&"rope"):
		var rope := Defs.item(&"rope")
		cost_text += " (rope in the Shimmer: no extra action)" if HotbarItems.quick_access(context.inventory, rope) \
				else " (1 to take the rope from the pack + 1 to tie)"
	lines.append(cost_text)
	lines.append(info[1])
	if not st.ok and st.reason != "":
		lines.append("Unavailable: %s" % st.reason)
	lines.append(_key_line(index))
	lines.append("» Drag to rearrange")
	return "\n".join(lines)


func _tool_tooltip(index: int, tool: ToolInstance) -> String:
	if tool == null:
		return "Tool\n%s" % _key_line(index)
	var grade: StringName = InventoryFeature.grade_letter({ "item": tool.def, "tool": tool })
	var lines := PackedStringArray([tool.def.display_name + ("" if grade == &"" else " (grade %s)" % grade)])
	lines.append("In hand" if context.tools.selected() == tool else "On the tool belt")
	if tool.def.max_durability > 0 and tool.def.tool_type == ToolDef.ToolType.PICKAXE:
		lines.append("Durability %d / %d%s" % [tool.durability, tool.def.max_durability, "" if tool.is_usable() else " (worn out)"])
	if tool.def.description != "":
		lines.append(tool.def.description)
	if in_combat_mode():
		lines.append("You can't change tools in the middle of combat.")
	else:
		lines.append("Click or press its key to take it in hand.")
	lines.append(_key_line(index))
	lines.append("» Drag to rearrange")
	return "\n".join(lines)


func _item_tooltip(index: int, item: ItemDef, n: int, quick: bool) -> String:
	var lines := PackedStringArray([item.display_name])
	lines.append("Carried: %d" % n if n > 0 else "None carried")
	var effect := HotbarItems.effect_text(item)
	if effect != "":
		lines.append(effect + ".")
	var action: StringName = HotbarItems.ITEM_ACTIONS.get(item.id, &"")
	if action != &"":
		lines.append("In combat: selects %s." % ACTION_INFO[action][0])
	if item.description != "":
		lines.append(item.description)
	if in_combat_mode() and combat != null:
		if action == &"" and HotbarItems.has_effect(item):
			var c: int = combat.item_use_cost(item)
			lines.append("Using it now costs %d action%s%s." % [c, "" if c == 1 else "s",
					"" if quick else " (1 to take it from the pack + 1 to use)"])
		elif action == &"" :
			lines.append("No combat use.")
	elif action == &"" and not HotbarItems.has_effect(item):
		lines.append("No use outside the workshop yet.")
	if quick:
		lines.append("In the Shimmer: free to take out in combat.")
	elif n > 0:
		lines.append("In the pack: taking it out in combat costs +1 action. Move it to the Shimmer to make it free.")
	lines.append(_key_line(index))
	lines.append("» Drag to rearrange, drag off the bar to remove")
	return "\n".join(lines)


# --- Reading (tests) ----------------------------------------------------------------------------

## Text of slot `index` as shown on the current tab: "Basic pickaxe  200/200", "WORN OUT", an
## action or item name. "" for an empty slot.
func slot_text(index: int) -> String:
	var e: Variant = layout.get_entry(current_tab(), index)
	if e == null:
		return ""
	match e.kind:
		&"action":
			return ACTION_INFO.get(e.id, [String(e.id)])[0]
		&"tool":
			var tool := _tool_for_slot(index)
			if tool == null:
				return String(e.id)
			var text := tool.def.display_name
			if tool.def.max_durability > 0 and tool.def.tool_type == ToolDef.ToolType.PICKAXE:
				text += "  " + ("%d/%d" % [tool.durability, tool.def.max_durability] if tool.is_usable() else "WORN OUT")
			return text
		&"item":
			return Defs.item(e.id).display_name if Defs.has_item(e.id) else String(e.id)
	return ""


## Slot of the tool in hand on the Tools tab, or -1.
func selected_slot() -> int:
	if context == null or context.tools.selected() == null:
		return -1
	var tab := HotbarLayout.default_tab(HotbarLayout.OVERWORLD)
	if current_tab() != tab:
		return -1
	for i in HotbarLayout.SIZE:
		if _tool_for_slot(i) == context.tools.selected():
			return i
	return -1


# --- Using buttons ----------------------------------------------------------------------------

func _on_slot_pressed(index: int) -> void:
	slots[index].set_pressed_no_signal(false)
	activate(index)


func _on_slot_hover(index: int, inside: bool) -> void:
	var target := Keybinds.slot_target(index)
	if inside:
		_hover_target = target
		var e: Variant = layout.get_entry(current_tab(), index)
		if e != null and e.kind == &"action" and combat != null:
			hover_cost = combat.action_cost(e.id)
			hover_offensive = e.id in Encounter.OFFENSIVE
		elif e != null and e.kind == &"item" and combat != null and Defs.has_item(e.id):
			var item := Defs.item(e.id)
			var action: StringName = HotbarItems.ITEM_ACTIONS.get(e.id, &"")
			hover_cost = combat.action_cost(action) if action != &"" else (combat.item_use_cost(item) if HotbarItems.has_effect(item) else 0)
			hover_offensive = false
	elif _hover_target == target:
		_hover_target = &""
		hover_cost = 0
		hover_offensive = false


## Presses slot `index` (click or key). Returns what happened, for tests.
func activate(index: int) -> String:
	if rebind_mode or context == null:
		return "rebinding"
	var e: Variant = layout.get_entry(current_tab(), index)
	if e == null:
		return "empty"
	match e.kind:
		&"action":
			if combat == null:
				return "not in combat"
			combat.select_action(e.id)
			return "selected %s" % e.id
		&"tool":
			if in_combat_mode():
				_note("You can't change tools in the middle of combat")
				return "locked"
			var tool := _tool_for_slot(index)
			if tool == null:
				return "missing"
			context.tools.select(context.tools.index_of(tool))
			return "tool %s" % tool.def.id
		&"item":
			if not Defs.has_item(e.id):
				return "unknown"
			return use_item(Defs.item(e.id))
	return "?"


## Uses an item button: in combat through the combat rules, otherwise straight away.
func use_item(item: ItemDef) -> String:
	if in_combat_mode() and combat != null:
		var action: StringName = HotbarItems.ITEM_ACTIONS.get(item.id, &"")
		if action != &"":
			if HotbarItems.total(context.inventory, item) <= 0:
				_note("No %s left" % item.display_name.to_lower())
				return "none"
			combat.select_action(action)
			return "selected %s" % action
		var r: String = combat.use_item(item)
		return r
	var stats_node := get_tree().get_first_node_in_group(&"player_stats") if is_inside_tree() else null
	var stats: PlayerStats = stats_node.stats if stats_node != null else null
	var msg := HotbarItems.use_overworld(context.inventory, stats, item)
	_note(msg)
	return msg


func _note(text: String) -> void:
	_last_note = text
	if context != null and context.hud != null:
		context.hud.show_hint(text, 2.5)


func last_note() -> String:
	return _last_note


## Shown just above the hotbar (combat hints).
func set_message(text: String) -> void:
	_message.text = text
	_message.visible = text != ""


# --- Keys -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not rebind_mode:
		return
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	get_viewport().set_input_as_handled()
	if k.echo:
		return
	if k.physical_keycode == KEY_ESCAPE or k.keycode == KEY_ESCAPE:
		if _hover_target == &"":
			stop_rebind()
		else:
			keybinds.clear(_hover_target)
			_set_status("Cleared every key from %s." % target_name(_hover_target))
		return
	var key := Keybinds.key_from_event(k)
	if key < 0:
		return
	bind_hovered(key)


## Rebind mode: adds `key` to the button under the mouse. Returns the status line.
func bind_hovered(key: int) -> String:
	if _hover_target == &"":
		return _set_status("Point at a hotbar button first, then press the key.")
	var others := keybinds.add(_hover_target, key)
	var text := "%s now on %s." % [Keybinds.key_label(key), target_name(_hover_target)]
	if not others.is_empty():
		var names := PackedStringArray()
		for t in others:
			names.append(target_name(t))
		text += "  Warning: %s is also on %s." % [Keybinds.key_label(key), ", ".join(names)]
	var control := Keybinds.game_control_for(key)
	if control != "":
		text += "  Note: %s is also the %s control." % [Keybinds.key_label(key), control]
	return _set_status(text)


func _set_status(text: String) -> String:
	_banner_status.text = text
	_banner_status.add_theme_color_override("font_color", UiTokens.WARNING if text.contains("Warning") else UiTokens.QUEST)
	_refresh_conflicts()
	return text


func _refresh_conflicts() -> void:
	var lines := PackedStringArray()
	var c := keybinds.conflicts()
	for key: int in c:
		var names := PackedStringArray()
		for t in c[key]:
			names.append(target_name(t))
		lines.append("%s is on %s" % [Keybinds.key_label(key), " and ".join(names)])
	_banner_conflicts.text = "" if lines.is_empty() else "Bound twice: " + ";  ".join(lines)


## Readable name of a key target: "slot 3 (Dash)", "End Turn".
func target_name(target: StringName) -> String:
	if target == &"end_turn":
		return "End Turn"
	var i := Keybinds.slot_index(target)
	if i < 0:
		return String(target)
	var e: Variant = layout.get_entry(current_tab(), i)
	var what := ""
	if e != null:
		match e.kind:
			&"action":
				what = ACTION_INFO.get(e.id, [String(e.id)])[0]
			_:
				what = Defs.item(e.id).display_name if Defs.has_item(e.id) else String(e.id)
	return "slot %d%s" % [i + 1, " (%s)" % what if what != "" else ""]


func _unhandled_input(event: InputEvent) -> void:
	# The Flow Mode key's release always counts, so a key let go while the bar was hidden never
	# stays held.
	if event.is_action_released(&"flow_mode") and _flow_key_down:
		flow_key_released()
		get_viewport().set_input_as_handled()
		return
	if rebind_mode or context == null or not is_visible_in_tree():
		return
	if event.is_action_pressed(&"flow_mode"):
		flow_key_pressed()
		get_viewport().set_input_as_handled()
		return
	if menu.visible and event.is_action_pressed(&"ui_cancel"):
		# Escape closes the Keys menu before it can reach the pause menu.
		close_menu()
		get_viewport().set_input_as_handled()
		return
	var key := Keybinds.key_from_event(event)
	if key < 0:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	if press_key(key) != "":
		get_viewport().set_input_as_handled()


## Runs whatever `key` is bound to. A key on two buttons uses the first and warns. Returns what
## happened ("" when the key isn't bound to anything that applies now).
func press_key(key: int) -> String:
	var targets := keybinds.targets_for(key)
	var usable: Array[StringName] = []
	for t in targets:
		if t == &"end_turn":
			if in_combat_mode():
				usable.append(t)
		else:
			usable.append(t)
	if usable.is_empty():
		return ""
	if usable.size() > 1:
		_note("%s is bound to %d buttons; using %s. Fix it with Keys > Rebind keys." % [
				Keybinds.key_label(key), usable.size(), target_name(usable[0])])
	var t := usable[0]
	if t == &"end_turn":
		if combat != null:
			combat.end_turn_pressed()
		return "end turn"
	return activate(Keybinds.slot_index(t))


# --- Menu and rebind mode ---------------------------------------------------------------------

func toggle_menu() -> void:
	if menu.visible:
		close_menu()
	else:
		open_menu()


func open_menu() -> void:
	menu.visible = true
	# Just above the hotbar, centred on it.
	var r := frame.get_global_rect()
	var parent_rect := (menu.get_parent() as Control).get_global_rect() if menu.get_parent() is Control else Rect2()
	menu.reset_size()
	menu.position = Vector2(r.end.x - menu.size.x, r.position.y - menu.size.y - 8) - parent_rect.position


func close_menu() -> void:
	menu.visible = false


## The menu's Rebind keys: closes the menu and starts rebind mode.
func start_rebind() -> void:
	close_menu()
	rebind_mode = true
	banner.visible = true
	_set_status("")
	rebind_mode_changed.emit(true)
	refresh()


func stop_rebind() -> void:
	rebind_mode = false
	banner.visible = false
	rebind_mode_changed.emit(false)
	refresh()


func reset_keys() -> void:
	keybinds.reset()
	_note("Keys reset: 1-9 and 0 on the top row, Space for End Turn")
	close_menu()


func reset_layout() -> void:
	layout.reset()
	_note("Hotbar layout reset")
	close_menu()


## Test helper: which button the mouse is over in rebind mode.
func set_hover_target(target: StringName) -> void:
	_hover_target = target


# --- Drag and drop ----------------------------------------------------------------------------

## Drag payload for a hotbar slot.
class SlotDrag:
	extends RefCounted
	var hotbar: Node
	var tab: StringName
	var index := -1


func drag_from(index: int) -> Variant:
	if layout.get_entry(current_tab(), index) == null:
		return null
	var d := SlotDrag.new()
	d.hotbar = self
	d.tab = current_tab()
	d.index = index
	return d


func can_drop(index: int, data: Variant) -> bool:
	if rebind_mode:
		return false
	if data is SlotDrag:
		return data.hotbar == self and data.tab == current_tab()
	if data is ItemDragData:
		return HotbarItems.is_usable(data.item)
	return false


func drop(index: int, data: Variant) -> void:
	if not can_drop(index, data):
		return
	if data is SlotDrag:
		layout.move(current_tab(), data.index, index)
	elif data is ItemDragData:
		if not layout.place_item(current_tab(), index, data.item.id):
			_note("The hotbar is full")


## A slot was dragged and let go somewhere that isn't a slot: item buttons come off the bar;
## actions and tools stay (they can only be rearranged).
func dropped_outside(index: int) -> void:
	var e: Variant = layout.get_entry(current_tab(), index)
	if e == null:
		return
	if e.kind == &"item":
		layout.remove(current_tab(), index)
		_note("Item button removed")


# --- Flow Mode ----------------------------------------------------------------------------------

## The Flow Mode key went down: a tap (let go before UiTokens.FLOW_HOLD_SECONDS) toggles Flow Mode,
## a hold opens its settings as soon as the hold time is reached.
func flow_key_pressed() -> void:
	if _flow_key_down:
		return
	_flow_key_down = true
	_flow_key_time = 0.0
	_flow_hold_opened = false


func flow_key_released() -> void:
	if not _flow_key_down:
		return
	_flow_key_down = false
	if not _flow_hold_opened:
		var fm := FlowMode.state()
		fm.toggle()
		_note("Flow Mode on" if fm.enabled else "Flow Mode off")


func _tick_flow_key(delta: float) -> void:
	if not _flow_key_down or _flow_hold_opened:
		return
	_flow_key_time += delta
	if _flow_key_time >= UiTokens.FLOW_HOLD_SECONDS:
		_flow_hold_opened = true
		open_flow_panel()


func toggle_flow_panel() -> void:
	if flow_panel.visible:
		flow_panel.close()
	else:
		open_flow_panel()


## Opens the settings just above the hotbar, right-aligned with its frame (kept on screen).
func open_flow_panel() -> void:
	close_menu()
	flow_panel.open()
	# Above the combat HUD, which joins the same layer later.
	flow_panel.move_to_front()
	flow_panel.reset_size()
	var r := frame.get_global_rect()
	var parent := flow_panel.get_parent() as Control
	var area := parent.get_global_rect() if parent != null else get_viewport_rect()
	var pos := Vector2(r.end.x - flow_panel.size.x, r.position.y - flow_panel.size.y - UiTokens.SPACE_S)
	pos.x = clampf(pos.x, area.position.x + UiTokens.SPACE_L, maxf(area.position.x + UiTokens.SPACE_L, area.end.x - flow_panel.size.x - UiTokens.SPACE_L))
	pos.y = maxf(pos.y, area.position.y + UiTokens.SPACE_L)
	flow_panel.position = pos - area.position


## Mirrors FlowMode: live label (on / off in words, not colour alone; the primary style when on),
## visibility.
func _sync_flow_button() -> void:
	var fm := FlowMode.state()
	flow_button.text = "Flow: On" if fm.enabled else "Flow: Off"
	flow_button.theme_type_variation = &"" if fm.enabled else &"SecondaryButton"
	flow_button.visible = fm.button_visible
	var key := FlowModePanel.key_label()
	flow_button.tooltip_text = "Flow Mode is %s\nClick for Flow Mode settings.\n%s: tap to turn it %s, hold for the settings.\nFlow Mode resolution is not in the game yet, so fights still open the tactical screen." % [
		"on" if fm.enabled else "off", key, "off" if fm.enabled else "on"]


# --- Pips -------------------------------------------------------------------------------------

## Pip states [action 1, action 2, offensive], each "full", "preview" or "empty". Preview is the
## static look of a pip the hovered / selected action would spend (nothing is spent).
func pip_states() -> PackedStringArray:
	var out := PackedStringArray(["empty", "empty", "empty"])
	if combat == null or combat.encounter == null:
		return out
	var p: Combatant = combat.encounter.player()
	if p == null:
		return out
	var mine: bool = combat.is_player_turn()
	var sel: StringName = combat.selected_action
	var preview: int = hover_cost if hover_cost > 0 else (combat.action_cost(sel) if sel != &"" else 0)
	var left := p.actions_left if mine else 0
	var spend := mini(preview, left) if mine else 0
	for i in 2:
		if i < left:
			out[i] = "preview" if i >= left - spend else "full"
	if mine and not p.offensive_used:
		out[2] = "preview" if (sel in Encounter.OFFENSIVE or hover_offensive) else "full"
	return out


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
	if st == "preview":
		# The painted preview and empty pips read alike in grayscale: a small ivory centre dot
		# gives the preview a different shape as well as a different colour.
		var c := at + PIP * 0.5
		_pips.draw_circle(c, UiTokens.HOTBAR_PREVIEW_DOT + 1.5, Color(UiTokens.NIGHT, 0.9))
		_pips.draw_circle(c, UiTokens.HOTBAR_PREVIEW_DOT, UiTokens.IVORY)


## The small red sunburst (the offensive pip's shape) in the bottom-left corner of a slot that
## holds an attack, so offensive actions read differently from the others by shape, not only by
## their symbol. Dimmed with the slot when the attack is unavailable. Drawn above the slot.
class OffensiveMark extends Control:
	func _init() -> void:
		name = "OffensiveMark"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		visible = false

	func _ready() -> void:
		# Redraw with the slot (its disabled state changes the tint).
		get_parent().draw.connect(queue_redraw)

	func _draw() -> void:
		var slot := get_parent() as BaseButton
		var sz := UiTokens.HOTBAR_OFFENSIVE_MARK
		var r := Rect2(Vector2(3, size.y - sz - 3), Vector2(sz, sz))
		var tint := Color(0.62, 0.62, 0.66, 0.55) if slot != null and slot.disabled else Color.WHITE
		var t := UiTheme.tex("ui_pip_offensive_full")
		if t != null:
			draw_texture_rect(t, r, false, tint)
		else:
			draw_circle(r.get_center(), sz * 0.35, UiTokens.HEALTH * tint)
