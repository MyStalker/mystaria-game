class_name HudHotbar
extends VBoxContainer
## The one hotbar (Baldur's Gate 3 style) for the overworld and for tactical combat, at the bottom
## centre of the screen, built for the 1920x1080 base and skinned as Morrie's approved v05 painted
## dock (assets/ui/hud_v05/00_README.md, checkpoints 1 and 2; reference
## art_source/hud_v05_reference/Mystaria_Painted_HUD_Soft_Edges_v05.png):
##
##          [ message / hint plate                                          ]
##   [= In hand | Combat F1  Wakecraft F2  ROWS 1-2 / 4   <> <> *  Flow  Keys   lock -row +row]
##   ---------------------------------------------------------------------------------------
##   [main][off] |  [ 12 slots ] ^  X  ( hourglass )
##               |  [ 12 slots ] |     End Turn
##                               v       Space
##
## - The dock is the washed violet window (HudDockSkin, nine-slice 26 px at 1x, 2x art on dense
##   screens without doubling the padding); chips, buttons and the message line sit on the small
##   washed plate. No gold perimeter. The old art (slot states, icons, hourglass, divider) is kept.
## - Out of combat the Tools tab is the overworld equipment: every carried tool has a slot, the
##   one in hand outlined in gold (pressing it takes it in hand). When combat starts that tab
##   closes and the Combat tab opens with every action, the action pool pips, Cancel and End
##   Turn; when combat ends it switches back. Wakecraft is in both and empty until spells exist.
##   Tabs are data (HotbarLayout.TABS). F1 (Keybinds &"tab_primary", input action
##   hotbar_tab_primary) shows Tools out of combat and Combat in combat; F2 (&"tab_wakecraft")
##   shows Wakecraft. Both are rebindable like any button (point at the chip in rebind mode) and
##   are separate from the slot shortcuts.
## - Rows: two rows show; a tab can have more (- row / + row, HotbarLayout). The grid scrolls by
##   whole rows: the scrollbar and its arrows, the mouse wheel over the grid, PageUp / PageDown
##   (hotbar_row_up / hotbar_row_down), and keyboard focus moving onto a hidden row. Hand slots,
##   tabs, pips and End Turn stay put. Scroll, rows and the lock are saved per tab (HotbarState).
## - Costs: under each ability's icon its cost (HotbarCost): a diamond per action and a sunburst
##   only if it uses the attack, read from CombatFeature (action_requirement / item_requirement:
##   Encounter's costs, the +1 to take an item or a rope out of the pack). Hovering or focusing a
##   slot previews the same requirement in the action pool: what is there lights as preview, and
##   only a missing requirement goes red with its x. Range, stance or "not your turn" never turn
##   a pip red. Hovering spends nothing.
## - Anything can be rearranged by dragging it to another slot (it swaps) unless the lock is on.
##   Usable items (potions, food, rope, supports, lights) dragged in from the pack become item
##   buttons that reuse the item's art; dragging an item button off the bar removes it.
## - Lights (R4, Stalker 2026-12-15): a lantern's button opens or closes its shutter (lit slot:
##   warm glow) without using a hand; a torch's button takes it into the off hand (or puts it
##   back), and only a torch held in the off hand gives light. The off-hand slot shows the torch.
## - Keys belong to slots by position on the page (BG3): 1-9 and 0 on the top row by default,
##   End Turn on Space, the tabs on F1 / F2. The Keys menu has Rebind keys (closes the menu, then
##   point at any button or tab and press a key to add it; a button can have several; Esc clears
##   the pointed-at button's keys; Esc with nothing pointed at, or Done, leaves), Reset keys and
##   Reset layout. A key on two buttons is allowed but warned about: orange key plate, a warning
##   in rebind mode, and a hint when it is pressed (only the first one fires).
## - End Turn: the painted hourglass, the title and the live key label sit in one inner box with
##   its own bottom inset, so the label never touches the ragged edge; a long rebound label is
##   cut with an ellipsis (the tooltip has every key).
## - Every button has a full tooltip: what it does, its cost, why it is unavailable, its keys.
##
## Layout and keys live in HotbarState (they survive maps and restarts).

signal rebind_mode_changed(on: bool)

const SLOT := Vector2(UiTokens.DOCK_SLOT, UiTokens.DOCK_SLOT)
const HAND_MAIN := Vector2(UiTokens.DOCK_HAND_MAIN, UiTokens.DOCK_HAND_MAIN)
const HAND_OFF := Vector2(UiTokens.DOCK_HAND_OFF, UiTokens.DOCK_HAND_OFF)
const PIP := Vector2(UiTokens.DOCK_POOL_PIP, UiTokens.DOCK_POOL_PIP)
const END_TURN_SIZE := Vector2(UiTokens.DOCK_END_TURN, UiTokens.DOCK_END_TURN)
## Width of the hands column (main + off + the gold arrow), so the tab chips start over the grid.
const HANDS_WIDTH := UiTokens.DOCK_HAND_MAIN + 6.0 + UiTokens.DOCK_HAND_OFF + 6.0 + 8.0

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
## Keybinds target per tab chip: F1 is the mode's first tab (Tools or Combat), F2 Wakecraft.
const TAB_TARGETS := { &"tools": &"tab_primary", &"combat": &"tab_primary", &"wakecraft": &"tab_wakecraft" }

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
## Pool preview: what the hovered / focused slot would cost (actions, and whether it uses the
## attack). Nothing is spent. Tests may set these directly.
var hover_cost := 0
var hover_offensive := false
## Exposed for tests. One slot per place on the current tab's page (row_count * 12).
var slots: Array[UiHotbarSlot] = []
var tab_buttons := {}
var main_hand: UiItemSlot
var off_hand: UiItemSlot
var cancel_button: UiActionSlot
var end_turn_button: TextureButton
var menu_button: Button
## Flow Mode's fixed, hideable button (toggle only until the N05 settings exist).
var flow_button: Button
var lock_button: Button
var row_minus_button: Button
var row_plus_button: Button
var scrollbar: VScrollBar
var menu: UiFrame
var banner: UiFrame
## The dock window (washed violet panel).
var frame: PanelContainer
## Flow Mode settings (N05): opened by the Flow Mode button, by holding the Flow Mode key
## (flow_mode input action), or from the Keys menu.
var flow_panel: FlowModePanel

var _message: Label
var _message_plate: PanelContainer
var _tabs: HBoxContainer
var _pips: HudDockParts.PoolPips
var _rows_label: Label
var _grid_clip: HudDockParts.GridClip
var _grid: GridContainer
var _scroll_col: VBoxContainer
var _arrow_up: HudDockParts.Arrow
var _arrow_down: HudDockParts.Arrow
var _combat_col: Control
var _end_turn_box: VBoxContainer
var _end_turn_label: Label
var _end_turn_key: Label
var _banner_status: Label
var _banner_conflicts: Label
var _hover_target: StringName = &""
var _tabs_for_mode: StringName = &""
var _last_note := ""
## Slot under the mouse / with keyboard focus (-1 none): its cost previews in the pool.
var _hover_slot := -1
var _focus_slot := -1
var _scroll_tween: Tween
var _shown_scroll := -1
var _shown_tab: StringName = &""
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
	add_theme_constant_override("separation", 8)
	active_tab = { HotbarLayout.OVERWORLD: HotbarLayout.default_tab(HotbarLayout.OVERWORLD),
		HotbarLayout.COMBAT: HotbarLayout.default_tab(HotbarLayout.COMBAT) }

	_message_plate = PanelContainer.new()
	_message_plate.name = "MessagePlate"
	_message_plate.add_theme_stylebox_override("panel", HudDockStyle.make(HudDockSkin.PLATE, Color.WHITE, Vector4(24, 4, 24, 5)))
	_message_plate.custom_minimum_size = Vector2(UiTokens.DOCK_MESSAGE_MIN_WIDTH, UiTokens.DOCK_MESSAGE_HEIGHT)
	_message_plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_message_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message_plate.visible = false
	add_child(_message_plate)
	_message = _label("", 17, UiTokens.IVORY)
	_message.name = "Message"
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message_plate.add_child(_message)

	frame = PanelContainer.new()
	frame.name = "Frame"
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	var pad := UiTokens.DOCK_PAD
	frame.add_theme_stylebox_override("panel", HudDockStyle.make(HudDockSkin.WINDOW, Color.WHITE, pad))
	add_child(frame)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	frame.add_child(col)

	col.add_child(_build_header())
	var rule := HudDockParts.Rule.new()
	rule.name = "HeaderRule"
	col.add_child(rule)

	var body := HBoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override("separation", UiTokens.SPACE_M)
	col.add_child(body)
	body.add_child(_build_hands())
	body.add_child(_build_grid())
	body.add_child(_build_combat_column())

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

func _build_header() -> Control:
	var top := HBoxContainer.new()
	top.name = "Header"
	top.custom_minimum_size.y = UiTokens.DOCK_HEADER_HEIGHT
	top.add_theme_constant_override("separation", 8)
	var hands := HBoxContainer.new()
	hands.custom_minimum_size.x = HANDS_WIDTH
	hands.add_theme_constant_override("separation", 6)
	hands.add_child(HudDockParts.Handle.new())
	var title := _label("In hand", 20, UiTokens.IVORY)
	title.name = "InHandTitle"
	title.add_theme_font_override("font", UiTheme.display_font())
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hands.add_child(title)
	top.add_child(hands)
	_tabs = HBoxContainer.new()
	_tabs.name = "Tabs"
	_tabs.add_theme_constant_override("separation", 8)
	top.add_child(_tabs)
	_rows_label = _label("", 13, UiTokens.DOCK_ROWS_TEXT)
	_rows_label.name = "RowsLabel"
	_rows_label.add_theme_font_override("font", UiTheme.ui_font(700))
	_rows_label.add_theme_constant_override("outline_size", 3)
	_rows_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rows_label.custom_minimum_size.x = 96
	_rows_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rows_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_rows_label.tooltip_text = "Rows\nTwo rows show at once; scroll with the wheel over the slots, the scrollbar or PageUp / PageDown."
	top.add_child(_rows_label)
	top.add_child(_gap())
	_pips = HudDockParts.PoolPips.new()
	_pips.hotbar = self
	_pips.tooltip_text = "Actions this turn\nDiamonds: your actions. Sunburst: your one attack.\nPoint at an ability to see what it would spend; red with an x is what it still needs."
	top.add_child(_pips)
	flow_button = Button.new()
	flow_button.name = "FlowModeButton"
	HudDockParts.style_button(flow_button)
	flow_button.custom_minimum_size = Vector2(92, UiTokens.DOCK_CHIP_HEIGHT)
	flow_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	flow_button.focus_mode = Control.FOCUS_NONE
	flow_button.pressed.connect(toggle_flow_panel)
	top.add_child(flow_button)
	FlowMode.state().changed.connect(_sync_flow_button)
	_sync_flow_button()
	menu_button = Button.new()
	menu_button.name = "KeysButton"
	menu_button.text = "Keys"
	HudDockParts.style_button(menu_button)
	menu_button.custom_minimum_size = Vector2(72, UiTokens.DOCK_CHIP_HEIGHT)
	menu_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_button.focus_mode = Control.FOCUS_NONE
	menu_button.tooltip_text = "Hotbar menu\nRebind keys, reset keys or reset the layout."
	menu_button.pressed.connect(toggle_menu)
	top.add_child(menu_button)
	top.add_child(_gap())
	lock_button = Button.new()
	lock_button.name = "LockButton"
	HudDockParts.style_button(lock_button)
	lock_button.toggle_mode = true
	lock_button.custom_minimum_size = Vector2(34, UiTokens.DOCK_CHIP_HEIGHT)
	lock_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lock_button.focus_mode = Control.FOCUS_NONE
	var lock_icon := UiTheme.tex("ui_badge_lock")
	if lock_icon != null:
		lock_button.icon = lock_icon
		lock_button.expand_icon = true
		lock_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock_button.add_theme_constant_override("icon_max_width", 16)
	else:
		lock_button.text = "L"
	lock_button.toggled.connect(func(on: bool) -> void:
		layout.set_locked(on)
		_note("Hotbar locked: dragging won't rearrange it" if on else "Hotbar unlocked"))
	top.add_child(lock_button)
	row_minus_button = Button.new()
	row_minus_button.name = "RowMinusButton"
	row_minus_button.text = "- row"
	HudDockParts.style_button(row_minus_button, 15)
	row_minus_button.custom_minimum_size = Vector2(58, UiTokens.DOCK_CHIP_HEIGHT)
	row_minus_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row_minus_button.focus_mode = Control.FOCUS_NONE
	row_minus_button.tooltip_text = "Remove a row\nTakes the last row off this tab when it is empty."
	row_minus_button.pressed.connect(remove_row)
	top.add_child(row_minus_button)
	row_plus_button = Button.new()
	row_plus_button.name = "RowPlusButton"
	row_plus_button.text = "+ row"
	HudDockParts.style_button(row_plus_button, 15)
	row_plus_button.custom_minimum_size = Vector2(58, UiTokens.DOCK_CHIP_HEIGHT)
	row_plus_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row_plus_button.focus_mode = Control.FOCUS_NONE
	row_plus_button.tooltip_text = "Add a row\nAdds an empty row of 12 slots to this tab (up to %d)." % HotbarLayout.MAX_ROWS
	row_plus_button.pressed.connect(add_row)
	top.add_child(row_plus_button)
	return top


func _gap() -> Control:
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.custom_minimum_size.x = 8
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


func _build_hands() -> Control:
	var row := HBoxContainer.new()
	row.name = "Hands"
	row.add_theme_constant_override("separation", 6)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.custom_minimum_size.x = HANDS_WIDTH
	main_hand = UiItemSlot.new()
	main_hand.name = "MainHand"
	main_hand.custom_minimum_size = HAND_MAIN
	main_hand.empty_label = "Main hand"
	main_hand.focus_mode = Control.FOCUS_NONE
	main_hand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(main_hand)
	off_hand = UiItemSlot.new()
	off_hand.name = "OffHand"
	off_hand.custom_minimum_size = HAND_OFF
	off_hand.empty_label = "Off hand"
	off_hand.focus_mode = Control.FOCUS_NONE
	off_hand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	off_hand.hint_lines = PackedStringArray(["Empty. A torch's hotbar button takes it in the off hand."])
	row.add_child(off_hand)
	row.add_child(_divider())
	return row


func _build_grid() -> Control:
	var wrap := HBoxContainer.new()
	wrap.name = "GridArea"
	wrap.add_theme_constant_override("separation", 6)
	var pitch := SLOT.y + UiTokens.DOCK_SLOT_GAP
	_grid_clip = HudDockParts.GridClip.new()
	_grid_clip.hotbar = self
	_grid_clip.custom_minimum_size = Vector2(HotbarLayout.COLUMNS * pitch - UiTokens.DOCK_SLOT_GAP,
			HotbarLayout.ROWS * pitch - UiTokens.DOCK_SLOT_GAP)
	_grid_clip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrap.add_child(_grid_clip)
	_grid = GridContainer.new()
	_grid.name = "Slots"
	_grid.columns = HotbarLayout.COLUMNS
	_grid.add_theme_constant_override("h_separation", int(UiTokens.DOCK_SLOT_GAP))
	_grid.add_theme_constant_override("v_separation", int(UiTokens.DOCK_SLOT_GAP))
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_grid_clip.add_child(_grid)

	_scroll_col = VBoxContainer.new()
	_scroll_col.name = "Scroll"
	_scroll_col.add_theme_constant_override("separation", 2)
	_scroll_col.custom_minimum_size = Vector2(UiTokens.DOCK_SCROLLBAR_WIDTH, _grid_clip.custom_minimum_size.y)
	_scroll_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrap.add_child(_scroll_col)
	_arrow_up = HudDockParts.Arrow.new(true)
	_arrow_up.name = "RowUp"
	_arrow_up.tooltip_text = "Scroll up a row\n» PageUp or the mouse wheel over the slots"
	_arrow_up.clicked.connect(scroll_rows.bind(-1))
	_scroll_col.add_child(_arrow_up)
	scrollbar = VScrollBar.new()
	scrollbar.name = "RowScrollBar"
	scrollbar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scrollbar.custom_minimum_size.x = UiTokens.DOCK_SCROLLBAR_WIDTH
	scrollbar.focus_mode = Control.FOCUS_NONE
	scrollbar.step = 1.0
	scrollbar.page = HotbarLayout.ROWS
	scrollbar.min_value = 0
	var track := StyleBoxFlat.new()
	track.bg_color = UiTokens.DOCK_SCROLL_TRACK
	track.set_corner_radius_all(4)
	track.content_margin_left = 4
	track.content_margin_right = 4
	var thumb := StyleBoxFlat.new()
	thumb.bg_color = UiTokens.DOCK_SCROLL_THUMB
	thumb.set_corner_radius_all(4)
	var thumb_hi := thumb.duplicate() as StyleBoxFlat
	thumb_hi.bg_color = UiTokens.DOCK_SCROLL_THUMB_HOVER
	scrollbar.add_theme_stylebox_override("scroll", track)
	scrollbar.add_theme_stylebox_override("scroll_focus", track)
	scrollbar.add_theme_stylebox_override("grabber", thumb)
	scrollbar.add_theme_stylebox_override("grabber_highlight", thumb_hi)
	scrollbar.add_theme_stylebox_override("grabber_pressed", thumb_hi)
	scrollbar.value_changed.connect(func(v: float) -> void: set_scroll(roundi(v)))
	_scroll_col.add_child(scrollbar)
	_arrow_down = HudDockParts.Arrow.new(false)
	_arrow_down.name = "RowDown"
	_arrow_down.tooltip_text = "Scroll down a row\n» PageDown or the mouse wheel over the slots"
	_arrow_down.clicked.connect(scroll_rows.bind(1))
	_scroll_col.add_child(_arrow_down)
	return wrap


## Cancel (the plain gold cross) and the End Turn box: hourglass, title and live key label in
## one inner layout with its own bottom inset.
func _build_combat_column() -> Control:
	var row := HBoxContainer.new()
	row.name = "CombatButtons"
	row.add_theme_constant_override("separation", 4)
	_combat_col = row
	cancel_button = UiActionSlot.new()
	cancel_button.name = "Cancel"
	cancel_button.icon_id = "icon_action_cancel"
	cancel_button.cost = 0
	cancel_button.show_cost = false
	cancel_button.bare = true
	cancel_button.custom_minimum_size = Vector2(UiTokens.DOCK_CANCEL, UiTokens.DOCK_CANCEL)
	cancel_button.focus_mode = Control.FOCUS_NONE
	cancel_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cancel_button.pressed.connect(func() -> void:
		if combat != null:
			combat.cancel_action())
	row.add_child(cancel_button)

	var inset := MarginContainer.new()
	inset.name = "EndTurnInset"
	inset.add_theme_constant_override("margin_bottom", int(UiTokens.DOCK_END_TURN_INSET))
	inset.add_theme_constant_override("margin_top", 0)
	inset.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(inset)
	_end_turn_box = VBoxContainer.new()
	_end_turn_box.name = "EndTurnBox"
	_end_turn_box.custom_minimum_size.x = UiTokens.DOCK_END_TURN_BOX_WIDTH
	_end_turn_box.add_theme_constant_override("separation", 0)
	_end_turn_box.alignment = BoxContainer.ALIGNMENT_END
	inset.add_child(_end_turn_box)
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
	_end_turn_box.add_child(end_turn_button)
	_end_turn_label = _label("End Turn", 19, UiTokens.GOLD)
	_end_turn_label.name = "EndTurnTitle"
	_end_turn_label.add_theme_font_override("font", UiTheme.display_font())
	_end_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_turn_label.clip_text = true
	_end_turn_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_end_turn_label.custom_minimum_size.x = UiTokens.DOCK_END_TURN_BOX_WIDTH
	_end_turn_box.add_child(_end_turn_label)
	_end_turn_key = _label("", 13, UiTokens.TEXT_DIM)
	_end_turn_key.name = "EndTurnKey"
	_end_turn_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_turn_key.clip_text = true
	_end_turn_key.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_end_turn_key.custom_minimum_size.x = UiTokens.DOCK_END_TURN_BOX_WIDTH
	_end_turn_box.add_child(_end_turn_key)
	return row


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
	col.add_child(_label("Point at any hotbar button or tab and press a key to add it. A button can have several keys.\nEsc clears the keys of the button you point at. Esc with nothing pointed at, or Done, finishes.",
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


## The gold double-headed line between the hands and the slots.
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
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(8, 84)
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


## One slot node per place on the current tab's page (rows change with - row / + row and tabs).
func _sync_slot_count() -> void:
	var want := layout.slot_count(current_tab())
	while slots.size() < want:
		var i := slots.size()
		var s := UiHotbarSlot.new()
		s.name = "Slot%d" % i
		s.hotbar = self
		s.index = i
		s.custom_minimum_size = SLOT
		s.focus_mode = Control.FOCUS_ALL
		s.toggle_mode = true
		s.cost = 0
		s.pressed.connect(_on_slot_pressed.bind(i))
		s.mouse_entered.connect(_on_slot_hover.bind(i, true))
		s.mouse_exited.connect(_on_slot_hover.bind(i, false))
		s.focus_entered.connect(_on_slot_focus.bind(i, true))
		s.focus_exited.connect(_on_slot_focus.bind(i, false))
		_grid.add_child(s)
		slots.append(s)
	while slots.size() > want:
		var s: UiHotbarSlot = slots.pop_back()
		if _hover_slot == s.index:
			_hover_slot = -1
		if _focus_slot == s.index:
			_focus_slot = -1
		_grid.remove_child(s)
		s.queue_free()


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
		refresh()


## F1: Tools out of combat, Combat in combat (the mode's first tab).
func select_primary_tab() -> StringName:
	select_tab(HotbarLayout.default_tab(mode))
	return current_tab()


## F2: Wakecraft (in both modes).
func select_wakecraft_tab() -> StringName:
	select_tab(&"wakecraft")
	return current_tab()


func _apply_mode() -> void:
	var fighting := in_combat_mode()
	_combat_col.visible = fighting
	_pips.visible = fighting
	if _tabs_for_mode != mode:
		_tabs_for_mode = mode
		for c in _tabs.get_children():
			_tabs.remove_child(c)
			c.queue_free()
		tab_buttons.clear()
		var group := ButtonGroup.new()
		for t in HotbarLayout.tabs_for(mode):
			var b := HudDockParts.Chip.new()
			b.name = "Tab_%s" % t.id
			b.label = t.label
			b.button_group = group
			var id: StringName = t.id
			b.pressed.connect(func() -> void: select_tab(id))
			var target: StringName = TAB_TARGETS.get(id, &"")
			b.mouse_entered.connect(func() -> void: _hover_target = target)
			b.mouse_exited.connect(func() -> void:
				if _hover_target == target:
					_hover_target = &"")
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
		var b: HudDockParts.Chip = tab_buttons[id]
		b.set_pressed_no_signal(id == current_tab())
		var target: StringName = TAB_TARGETS.get(id, &"")
		b.key_text = keybinds.short_label(target)
		b.key_conflict = keybinds.has_conflict(target)
		b.rebind_mode = rebind_mode
		var keys := keybinds.full_label(target)
		var info := HotbarLayout.tab_info(id)
		b.tooltip_text = "%s\n%s\n%s" % [info.get("label", String(id)), _tab_blurb(id),
				"» Key: %s" % keys if keys != "" else "» No key (Keys menu > Rebind keys, then point at this tab)"]
		b.queue_redraw()


# --- Each frame -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	HudDockStyle.hi = HudDockSkin.use_2x(self)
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
	_sync_slot_count()
	var pool := _pool()
	for i in slots.size():
		_show_slot(slots[i], layout.get_entry(tab, i), pool)
	_sync_tab_buttons()
	_refresh_rows()
	_refresh_hands()
	if in_combat_mode():
		_refresh_combat()
	_pips.queue_redraw()


## Rows label, scrollbar, arrows and the grid's offset for the current tab's saved scroll.
func _refresh_rows() -> void:
	var tab := current_tab()
	var rows := layout.row_count(tab)
	var first := layout.get_scroll(tab)
	_rows_label.text = "ROWS %d-%d / %d" % [first + 1, mini(first + HotbarLayout.ROWS, rows), rows]
	scrollbar.max_value = rows
	scrollbar.page = HotbarLayout.ROWS
	if roundi(scrollbar.value) != first:
		scrollbar.set_value_no_signal(first)
	scrollbar.visible = true
	_arrow_up.enabled = first > 0
	_arrow_down.enabled = first < layout.max_scroll(tab)
	row_plus_button.disabled = rows >= HotbarLayout.MAX_ROWS
	row_minus_button.disabled = rows <= HotbarLayout.MIN_ROWS
	if lock_button.button_pressed != layout.locked:
		lock_button.set_pressed_no_signal(layout.locked)
	lock_button.tooltip_text = "Layout %s\n%s" % ["locked" if layout.locked else "unlocked",
			"Dragging won't move or remove anything. Click to unlock." if layout.locked
			else "Click to lock the layout so a stray drag can't rearrange it."]
	if first != _shown_scroll or tab != _shown_tab:
		var instant := tab != _shown_tab or _shown_scroll < 0
		_shown_scroll = first
		_shown_tab = tab
		_move_grid(first, instant)


func _row_pitch() -> float:
	return SLOT.y + UiTokens.DOCK_SLOT_GAP


func _move_grid(first: int, instant: bool) -> void:
	var y := -first * _row_pitch()
	if _scroll_tween != null:
		_scroll_tween.kill()
		_scroll_tween = null
	if instant or AccessibilitySettings.reduced_effects() or not is_inside_tree():
		_grid.position.y = y
		return
	_scroll_tween = create_tween()
	_scroll_tween.tween_property(_grid, "position:y", y, UiTokens.DOCK_SCROLL_SECONDS) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## The grid's offset now (tests).
func grid_offset() -> float:
	return _grid.position.y


## First visible row of the current tab.
func scroll_row() -> int:
	return layout.get_scroll(current_tab())


## Scrolls the current tab by `rows` (wheel, arrows, PageUp / PageDown). Returns the first row.
func scroll_rows(rows: int) -> int:
	return set_scroll(scroll_row() + rows)


func set_scroll(row: int) -> int:
	var r := layout.set_scroll(current_tab(), row)
	_refresh_rows()
	return r


## Whether slot `index` is in the two rows showing.
func slot_visible(index: int) -> bool:
	var row := HotbarLayout.row_of(index)
	var first := scroll_row()
	return row >= first and row < first + HotbarLayout.ROWS


func add_row() -> bool:
	var ok := layout.add_row(current_tab())
	if not ok:
		_note("A tab has at most %d rows" % HotbarLayout.MAX_ROWS)
	refresh()
	return ok


func remove_row() -> bool:
	var tab := current_tab()
	var ok := layout.remove_row(tab)
	if not ok:
		_note("Two rows always stay" if layout.row_count(tab) <= HotbarLayout.MIN_ROWS
				else "Empty the last row first: drag what's in it to another slot")
	refresh()
	return ok


## Rascal's action pool now ({} out of combat).
func _pool() -> Dictionary:
	if combat == null or combat.encounter == null:
		return HotbarCost.pool(0, 0, false, false)
	return combat.action_pool()


## What an entry would need to use now, from the gameplay resolver ({} for tools / empty).
func requirement_for(e: Variant) -> Dictionary:
	if e == null or combat == null:
		return {}
	match e.kind:
		&"action":
			return combat.action_requirement(e.id)
		&"item":
			if Defs.has_item(e.id):
				return combat.item_requirement(Defs.item(e.id))
	return {}


## The slot whose cost previews in the pool: the one under the mouse, else the focused one.
func preview_slot() -> int:
	return _hover_slot if _hover_slot >= 0 else _focus_slot


func _show_slot(s: UiHotbarSlot, e: Variant, pool: Dictionary = {}) -> void:
	var target := Keybinds.slot_target(s.index)
	s.key_text = keybinds.short_label(target)
	s.key_conflict = keybinds.has_conflict(target)
	s.rebind_mode = rebind_mode
	s.missing_line = ""
	if e == null or (e.kind == &"item" and not Defs.has_item(e.id)):
		s.kind = &""
		s.item = null
		s.tool = null
		s.icon_id = ""
		s.cost = 0
		s.pips = PackedStringArray()
		s.pip_attack = false
		s.disabled = false
		s.set_pressed_no_signal(false)
		s.tooltip_text = _empty_tooltip(s.index)
		return
	s.kind = e.kind
	var live := s.index == preview_slot()
	match e.kind:
		&"action":
			s.item = null
			s.tool = null
			s.icon_id = ACTION_ICONS.get(e.id, "")
			var req: Dictionary = combat.action_requirement(e.id) if combat != null \
					else HotbarCost.requirement(int(Encounter.ACTION_COSTS.get(e.id, 1)), Encounter.uses_attack(e.id))
			s.cost = int(req.actions)
			s.pips = HotbarCost.icon_states(req, pool, live)
			s.pip_attack = bool(req.attack)
			var st: Dictionary = combat.action_state(e.id) if combat != null else { "ok": false, "reason": "Only in combat" }
			s.disabled = not st.ok and not rebind_mode
			s.set_pressed_no_signal(combat != null and combat.selected_action == e.id)
			s.in_hand = false
			s.tooltip_text = _action_tooltip(s.index, e.id, req, pool, st)
			if HotbarCost.is_missing_line(req, pool):
				s.missing_line = HotbarCost.cost_line(req, pool)
		&"tool":
			var tool := _tool_for_slot(s.index)
			s.tool = tool
			s.item = tool.def if tool != null else Defs.item(e.id)
			s.icon_id = ""
			s.cost = 0
			s.pips = PackedStringArray()
			s.pip_attack = false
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
			if item is LightItemDef:
				_show_light_slot(s, item as LightItemDef)
				return
			var req := requirement_for(e) if in_combat_mode() else {}
			s.pips = HotbarCost.icon_states(req, pool, live) if not req.is_empty() else PackedStringArray()
			s.pip_attack = bool(req.get("attack", false))
			s.disabled = in_combat_mode() and not rebind_mode and (combat == null or not combat.is_player_turn())
			s.set_pressed_no_signal(false)
			s.tooltip_text = _item_tooltip(s.index, item, s.count, quick, req, pool)
			if not req.is_empty() and HotbarCost.is_missing_line(req, pool):
				s.missing_line = HotbarCost.cost_line(req, pool)


## A lantern or torch button: lit glow while it gives light, no retrieval cost (a lantern hangs at
## the belt; a torch can't be taken in hand in combat at all), its own tooltip.
func _show_light_slot(s: UiHotbarSlot, item: LightItemDef) -> void:
	var tools := context.tools
	var held := tools.off_hand == item
	if held:
		s.count += 1
	s.lit = tools.lit_lantern(context.inventory) == item if ToolBelt.is_lantern(item) else held
	s.retrieval = false
	s.from_shimmer = false
	s.pips = PackedStringArray()
	s.pip_attack = false
	if ToolBelt.is_lantern(item):
		# Free in combat (spends no actions), on Rascal's turn, once per turn (Stalker, December 16).
		s.disabled = in_combat_mode() and not rebind_mode and (combat == null or not combat.is_player_turn()
				or (combat.has_method(&"lantern_toggle_blocked") and combat.lantern_toggle_blocked() != ""))
	else:
		s.disabled = in_combat_mode() and not rebind_mode
	s.set_pressed_no_signal(false)
	s.tooltip_text = _light_tooltip(s.index, item, s.count, s.lit)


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
	var off := context.tools.off_hand
	if off == null:
		off_hand.show_stack(null)
		off_hand.hint_lines = PackedStringArray(["Empty. A torch's hotbar button takes it in the off hand.",
				"A lantern needs no hand: its hotbar button opens the shutter."])
	else:
		off_hand.show_stack({ "item": off, "qty": 1 })
		off_hand.hint_lines = PackedStringArray(["In Rascal's off hand%s." % (": burning" if context.tools.light_on() else ""),
				"Press its hotbar button again to put it away."])
	off_hand.equipped = off != null


func _refresh_combat() -> void:
	var mine: bool = combat != null and combat.is_player_turn()
	cancel_button.disabled = not mine or combat.selected_action == &""
	cancel_button.tooltip_text = "Cancel\nDrop the selected action without spending anything.\n» Esc or right click"
	end_turn_button.disabled = (not mine or combat.is_busy()) and not rebind_mode
	var keys := keybinds.full_label(&"end_turn")
	var short := keybinds.short_label(&"end_turn")
	_end_turn_key.text = short if short != "" else "No key"
	_end_turn_label.modulate.a = 0.55 if end_turn_button.disabled else 1.0
	_end_turn_key.modulate.a = 0.55 if end_turn_button.disabled else 1.0
	end_turn_button.tooltip_text = "End Turn\nFinish Rascal's turn; unused actions are lost.\n» %s" % (
			"Key: " + keys if keys != "" else "No key: use Rebind keys in the Keys menu")


## The End Turn key label as shown (tests: a long rebound label is cut, never spilled).
func end_turn_key_label() -> Label:
	return _end_turn_key


func end_turn_box() -> Control:
	return _end_turn_box


# --- Tooltips ---------------------------------------------------------------------------------

func _key_line(index: int) -> String:
	var keys := keybinds.full_label(Keybinds.slot_target(index))
	var line := "» Key: %s" % keys if keys != "" else "» No key (Keys menu > Rebind keys)"
	if keybinds.has_conflict(Keybinds.slot_target(index)):
		line += "  (also on another button!)"
	return line


func _empty_tooltip(index: int) -> String:
	return "Empty slot\nDrag an action here to move it, or a potion, food or rope from the pack to make an item button.\n%s" % _key_line(index)


## Name, then the cost in the pip reference's words ("Spends 2 actions and your attack for this
## turn." / "1 more action needed." / "Already attacked this turn."), then what it does, any other
## reason it can't be used now, keys.
func _action_tooltip(index: int, id: StringName, req: Dictionary, pool: Dictionary, st: Dictionary) -> String:
	var info: Array = ACTION_INFO.get(id, [String(id).capitalize(), ""])
	var lines := PackedStringArray([info[0]])
	var cost_text := HotbarCost.cost_line(req, pool)
	if id == Encounter.CAPTURE and context != null and Defs.has_item(&"rope"):
		var rope := Defs.item(&"rope")
		cost_text += " (rope in the Shimmer: no extra action)" if HotbarItems.quick_access(context.inventory, rope) \
				else " (1 to take the rope from the pack + 1 to tie)"
	lines.append(cost_text)
	lines.append(info[1])
	# A cost the pips already show isn't repeated; any other blocker (stance, a dash already
	# taken, not your turn) is.
	if not st.ok and st.reason != "" and not (HotbarCost.is_missing_line(req, pool) and _is_cost_reason(st.reason)):
		lines.append("Unavailable: %s" % st.reason)
	lines.append(_key_line(index))
	lines.append("» Drag to rearrange")
	return "\n".join(lines)


## Encounter's reasons that are about the cost itself (the pips already say them).
static func _is_cost_reason(reason: String) -> bool:
	return reason.begins_with("Needs ") or reason == "Already attacked this turn"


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


func _light_tooltip(index: int, item: LightItemDef, n: int, lit: bool) -> String:
	var lines := PackedStringArray([item.display_name])
	if ToolBelt.is_lantern(item):
		lines.append("Lit: the shutter is open." if lit else ("Shutter closed." if n > 0 else "None carried"))
		lines.append("Free: spends no actions, once per turn." if in_combat_mode() else "Hangs at the belt: no hand needed.")
		lines.append("Click or press its key (or L) to open or close the shutter.")
	else:
		lines.append("Burning in the off hand." if lit else ("Carried: %d" % n if n > 0 else "None carried"))
		lines.append("Only gives light held in the off hand.")
		if in_combat_mode():
			lines.append("You can't change what's in your hands in the middle of combat.")
		else:
			lines.append("Click or press its key to put it away." if lit else "Click or press its key to take it in the off hand.")
	lines.append("Light reaches %.1f tiles." % item.light_radius_tiles)
	lines.append(_key_line(index))
	lines.append("» Drag to rearrange, drag off the bar to remove")
	return "\n".join(lines)


func _item_tooltip(index: int, item: ItemDef, n: int, quick: bool, req: Dictionary = {}, pool: Dictionary = {}) -> String:
	var lines := PackedStringArray([item.display_name])
	if not req.is_empty() and (int(req.actions) > 0 or bool(req.attack)):
		var line := HotbarCost.cost_line(req, pool)
		if not quick and n > 0 and not HotbarCost.is_missing_line(req, pool):
			line += " (1 to take it from the pack + 1 to use)"
		lines.append(line)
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
	for i in layout.slot_count(tab):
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
		_hover_slot = index
	else:
		if _hover_target == target:
			_hover_target = &""
		if _hover_slot == index:
			_hover_slot = -1
	_sync_hover_cost()


## Points the pool preview at slot `index` as if the mouse were over it (-1 clears). For tests
## and captures; nothing is spent.
func hover_slot(index: int) -> void:
	if _hover_slot >= 0:
		_on_slot_hover(_hover_slot, false)
	if index >= 0:
		_on_slot_hover(index, true)


## Keyboard focus on a slot previews its cost like hovering, and scrolls its row into view.
func _on_slot_focus(index: int, entered: bool) -> void:
	if entered:
		_focus_slot = index
		if not slot_visible(index):
			var row := HotbarLayout.row_of(index)
			set_scroll(row if row < scroll_row() else row - HotbarLayout.ROWS + 1)
	elif _focus_slot == index:
		_focus_slot = -1
	_sync_hover_cost()


## hover_cost / hover_offensive follow the previewed slot (nothing is spent).
func _sync_hover_cost() -> void:
	var req := requirement_for(layout.get_entry(current_tab(), preview_slot())) if preview_slot() >= 0 else {}
	hover_cost = int(req.get("actions", 0))
	hover_offensive = bool(req.get("attack", false))
	refresh()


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
	if item is LightItemDef:
		return use_light(item as LightItemDef)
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


## A lantern's button opens or closes its shutter (no hand, free); a torch's button takes it into
## the off hand or puts it back (not in combat, like changing tools). Returns what happened:
## "lit", "shuttered", "held", "stowed", or why nothing changed.
func use_light(item: LightItemDef) -> String:
	var tools := context.tools
	if ToolBelt.is_lantern(item):
		if in_combat_mode() and combat != null and combat.has_method(&"lantern_toggle_blocked"):
			var why: String = combat.lantern_toggle_blocked()
			if why != "":
				_note(why)
				return "not your turn" if not combat.is_player_turn() else "once per turn"
		elif in_combat_mode() and combat != null and not combat.is_player_turn():
			_note("Wait for your turn")
			return "not your turn"
		if context.inventory == null or context.inventory.count(item) <= 0:
			_note("No %s carried" % item.display_name.to_lower())
			return "none"
		var lit: bool = tools.toggle_lantern(context.inventory, item)
		if in_combat_mode() and combat != null and combat.has_method(&"note_lantern_toggled"):
			combat.note_lantern_toggled()
		_update_lights()
		_note("%s lit" % item.display_name if lit else "%s shuttered" % item.display_name)
		return "lit" if lit else "shuttered"
	if in_combat_mode():
		_note("You can't change what's in your hands in the middle of combat")
		return "locked"
	var r := tools.take_torch(context.inventory, item)
	match r:
		"held":
			_note("%s in the off hand" % item.display_name)
		"stowed":
			_note("%s put away" % item.display_name)
		"full":
			_note("No room in the pack")
		_:
			_note("No %s carried" % item.display_name.to_lower())
	_update_lights()
	return r


## Re-traces the lights now so a toggled lantern lights (or darkens) the same frame.
func _update_lights() -> void:
	var lighting := get_tree().get_first_node_in_group(&"lighting") if is_inside_tree() else null
	if lighting != null and lighting.has_method(&"update_now"):
		lighting.update_now()


func _note(text: String) -> void:
	_last_note = text
	if context != null and context.hud != null:
		context.hud.show_hint(text, 2.5)


func last_note() -> String:
	return _last_note


## Shown just above the hotbar on the washed plate (combat hints).
func set_message(text: String) -> void:
	_message.text = text
	_message_plate.visible = text != ""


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


## Readable name of a key target: "slot 3 (Dash)", "End Turn", "the Tools / Combat tab".
func target_name(target: StringName) -> String:
	if target == &"end_turn":
		return "End Turn"
	if Keybinds.is_tab_target(target):
		return "the " + Keybinds.target_label(target)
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
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	# Row scrolling (PageUp / PageDown by default; fixed input actions, exact modifiers).
	if event.is_action_pressed(&"hotbar_row_up", true, true):
		scroll_rows(-1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"hotbar_row_down", true, true):
		scroll_rows(1)
		get_viewport().set_input_as_handled()
		return
	var key := Keybinds.key_from_event(event)
	if key < 0:
		# The tab keys are input actions too (Keybinds keeps their key events in step); a
		# non-key event mapped onto them (a pad button) switches tabs directly.
		for t: StringName in Keybinds.TAB_ACTIONS:
			if event.is_action_pressed(Keybinds.TAB_ACTIONS[t], false, true):
				press_target(t)
				get_viewport().set_input_as_handled()
				return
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
	return press_target(usable[0])


## Runs one key target: a slot, End Turn, or a tab key (F1: Tools out of combat / Combat in
## combat; F2: Wakecraft). Returns what happened.
func press_target(t: StringName) -> String:
	match t:
		&"end_turn":
			if combat != null:
				combat.end_turn_pressed()
			return "end turn"
		&"tab_primary":
			return "tab %s" % select_primary_tab()
		&"tab_wakecraft":
			return "tab %s" % select_wakecraft_tab()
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
	_note("Keys reset: 1-9 and 0 on the top row, Space for End Turn, F1 / F2 for the tabs")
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
	if layout.locked or layout.get_entry(current_tab(), index) == null:
		return null
	var d := SlotDrag.new()
	d.hotbar = self
	d.tab = current_tab()
	d.index = index
	return d


func can_drop(index: int, data: Variant) -> bool:
	if rebind_mode or layout.locked:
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
	if e == null or layout.locked:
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

## The action pool's pip states (HotbarCost.pool_states): one per action diamond, then the attack
## sunburst last ([action 1, action 2, attack] for a two-action turn). Each is "full", "empty",
## "preview" (the hovered / focused / selected ability would spend it; nothing is spent) or
## "missing" (it needs it and it isn't there). Uncapped: a cost bigger than what is left shows
## its missing actions instead of being clamped away.
func pip_states() -> PackedStringArray:
	var pool := _pool()
	if combat == null or combat.encounter == null or combat.encounter.player() == null:
		return HotbarCost.pool_states({}, HotbarCost.pool(0, 2, false, false))
	return HotbarCost.pool_states(preview_requirement(), pool)


## What the pool previews now: the hovered or focused slot, else hover_cost / hover_offensive
## (tests), else the selected action. {} when nothing.
func preview_requirement() -> Dictionary:
	if combat == null:
		return {}
	if preview_slot() >= 0:
		var req := requirement_for(layout.get_entry(current_tab(), preview_slot()))
		if not req.is_empty():
			return req
	if hover_cost > 0 or hover_offensive:
		return HotbarCost.requirement(hover_cost, hover_offensive)
	var sel: StringName = combat.selected_action
	if sel != &"":
		return combat.action_requirement(sel)
	return {}
