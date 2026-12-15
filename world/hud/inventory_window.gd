class_name HudInventoryWindow
extends UiFrame
## Rascal's pack in full (Tab or I), in the dark watercolor UI (1920x1080 layout). Three pages:
##
##   Pack       equipment and pack combined (INVENTORY_DESIGN.md, approved inventory UI): the
##              13 equipment positions around a placeholder figure (2 hands, 10 accessories,
##              1 armour ensemble), the three weightless Shimmer slots below the figure, the
##              symbol filter bar (UiFilterBar), the scrollable pack grid (UiItemGrid), the tool
##              belt (professional shortcuts) and the load bar.
##   Hero       (N03, HudHeroPage) his hero level and combat XP, the five attributes and what
##              each feeds, and every derived number with an inspectable breakdown (HeroStats).
##   Professions (N03, HudProfessionsPage) one symbol-first tile per implemented profession
##              (XpTracks), with its tier guide and step records (ProfessionSummary).
##   Level up   (work in progress, HudLevelUpPage) spend attribute and training points with a
##              before/after preview of every derived number and an explicit Confirm. The level-up
##              notice (HudLevelUpNotice) opens it. The tab shows how many points wait.
##
## Mouse:
##   click         a pack stack goes to the Shimmer, a Shimmer stack back to the pack;
##                 a belt tool goes into Rascal's hands
##   drag          moves a stack onto any slot (empty: move, same item: top up, other: swap);
##                 drag a tool onto the belt or a hand to equip it, a belt tool onto the pack to
##                 stow it
##   right-click   equips a tool from the pack or Shimmer, stows a carried tool in the pack
## While a stack is dragged or hovered, the load bar previews the weight change (into the Shimmer
## is weightless). Equipping and stowing are refused during combat.
##
## Hovering, focusing or dragging something that can be held lights the hand slots it fits
## (two-handed gear lights both). Every item slot shows the rich item tooltip (UiItemTooltip via
## ItemInspection): sources, uses, properties, a small recipe diagram, a comparison with the tool
## in hand and the projected load.
##
## Accessories and armour have no items yet: their slots are labelled placeholders, and the two
## accessory identities the design leaves open read "Undecided".
##
## Drag data is ItemDragData, so other windows (the hotbar) can accept these drags as they are.

const COLUMNS := 6
const VISIBLE_ROWS := 3
## Equipment positions around the figure: id, empty label, column (0 left, 1 right). Codex lists
## eight accessories; the latest author instruction calls for ten, and the last two identities
## are undecided (INVENTORY_DESIGN.md, "Equipment (author revision)").
const ACCESSORIES := [
	[&"head", "Head", 0], [&"neck", "Neck", 0], [&"arms", "Arms", 0], [&"hands", "Hands", 0],
	[&"waist", "Waist", 0], [&"feet", "Feet", 1], [&"ring_1", "Ring 1", 1], [&"ring_2", "Ring 2", 1],
	[&"accessory_9", "Not yet decided", 1], [&"accessory_10", "Not yet decided", 1],
]
const UNDECIDED := [&"accessory_9", &"accessory_10"]
const HINT_EQUIP := "» Right-click: take in hand"
const HINT_STOW := "» Right-click: stow in the pack"
const HINT_DRAG := "» Drag to move. Click: to the Shimmer and back"
## Pages: Pack (0), Hero (1), Professions (2), Level up (3).
const PAGE_TABS := ["Pack", "Hero", "Professions", "Level up"]
const PAGE_LEVEL_UP := 3
const PAGE_TITLES := ["Rascal's pack", "Hero sheet", "Rascal's professions", "Level up (work in progress)"]
const PAGE_HINTS := [
	"Drag items to move them.   Click: to the Shimmer and back.   Right-click: equip or stow a tool.   Tab or I closes this.",
	"Select a number to see what adds up to it.   Tab or I closes this.",
	"Select a profession to see its tiers and step records.   Tab or I closes this.",
	"Plan with + and -, select a number to see its breakdown, then Confirm.   Tab or I closes this.",
]

var inventory: Inventory
var tools: ToolBelt
var carry_load: CarryLoad

## Slots, exposed for tests (each is a UiItemSlot, a Button).
var pack_buttons: Array[Button] = []
var shimmer_buttons: Array[Button] = []
var belt_buttons: Array[Button] = []
## Main hand and off hand.
var hand_buttons: Array[Button] = []
## Every equipment position by id (main_hand, off_hand, armour and the ten accessories).
var equipment_buttons: Dictionary = {}
var filter_bar: UiFilterBar
var pack_grid: UiItemGrid
var page_tabs: Array[Button] = []
var search_box: LineEdit
var close_button: Button
var weight_bar: UiWeightBar
var hero_page: HudHeroPage
var professions_page: HudProfessionsPage
var level_up_page: HudLevelUpPage
## Every XP bar on the character pages: combat (Hero page), then one per profession.
var xp_bars: Array[UiXpBar]:
	get:
		var out: Array[UiXpBar] = [hero_page.xp_bar]
		out.append_array(professions_page.xp_bars)
		return out

var _pages: Array[Control] = []
var _belt_col: HBoxContainer
var _pack_title: Label
var _shimmer_title: Label
var _shimmer_row: HBoxContainer
var _tool_labels: Array[Label] = []
var _title: Label
var _hint: Label
var _hovered: UiItemSlot


func _init() -> void:
	super()
	name = "InventoryWindow"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_M)
	add_child(col)

	# Title row: title, page tabs, close.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UiTokens.SPACE_L)
	col.add_child(head)
	_title = Label.new()
	_title.text = PAGE_TITLES[0]
	_title.theme_type_variation = &"DisplayTitle"
	head.add_child(_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var page_group := ButtonGroup.new()
	for i in PAGE_TABS.size():
		var tab := _tab(PAGE_TABS[i], page_group, i == 0)
		tab.custom_minimum_size = Vector2(150, UiTokens.TAB_MIN.y)
		tab.pressed.connect(show_page.bind(i))
		head.add_child(tab)
		page_tabs.append(tab)
	close_button = Button.new()
	close_button.text = "Close"
	close_button.theme_type_variation = &"SecondaryButton"
	close_button.custom_minimum_size = UiTokens.BUTTON_MIN
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(func() -> void: visible = false)
	head.add_child(close_button)
	col.add_child(_divider())

	var pack_page := _build_pack_page()
	col.add_child(pack_page)
	_pages.append(pack_page)
	hero_page = HudHeroPage.new()
	professions_page = HudProfessionsPage.new()
	level_up_page = HudLevelUpPage.new()
	level_up_page.confirmed.connect(_on_level_up_confirmed)
	for page: Control in [hero_page, professions_page, level_up_page]:
		page.visible = false
		col.add_child(page)
		_pages.append(page)

	_hint = Label.new()
	_hint.theme_type_variation = &"DenseLabel"
	_hint.text = PAGE_HINTS[0]
	col.add_child(_hint)
	visibility_changed.connect(refresh)


func _build_pack_page() -> Control:
	var body := HBoxContainer.new()
	body.name = "PackPage"
	body.add_theme_constant_override("separation", UiTokens.SPACE_XL)

	# Left: the equipment around the figure, the hands, and the Shimmer below, on an ivory card.
	var card := PanelContainer.new()
	card.theme_type_variation = &"IvoryPanel"
	body.add_child(card)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", UiTokens.SPACE_S)
	card.add_child(left)
	var around := HBoxContainer.new()
	around.add_theme_constant_override("separation", UiTokens.SPACE_M)
	around.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_child(around)
	var cols: Array[VBoxContainer] = []
	for c in 2:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", UiTokens.SPACE_S)
		cols.append(v)
	around.add_child(cols[0])
	var figure := EquipmentFigure.new()
	around.add_child(figure)
	around.add_child(cols[1])
	for a: Array in ACCESSORIES:
		var slot := _equipment_slot(a[0], a[1])
		if a[0] in UNDECIDED:
			slot.hint_lines = ["Accessory slot: which accessory goes here is not decided yet."]
		else:
			slot.hint_lines = ["%s accessory: none exists yet." % a[1]]
		cols[a[2]].add_child(slot)
	# The armour ensemble on the chest, the two hands at the hips.
	var top_gap := Control.new()
	top_gap.custom_minimum_size.y = UiTokens.EQUIPMENT_FIGURE.y * 0.2
	top_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	figure.add_child(top_gap)
	var armour := _equipment_slot(&"armour", "Armour")
	armour.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	armour.hint_lines = ["Armour ensemble: one ensemble gives all protection. None exists yet."]
	figure.add_child(armour)
	var mid_gap := Control.new()
	mid_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	figure.add_child(mid_gap)
	var hands := HBoxContainer.new()
	hands.add_theme_constant_override("separation", UiTokens.SPACE_M)
	hands.alignment = BoxContainer.ALIGNMENT_CENTER
	figure.add_child(hands)
	for i in 2:
		var slot := _equipment_slot([&"main_hand", &"off_hand"][i], ["Main hand", "Off hand"][i])
		hands.add_child(slot)
		hand_buttons.append(slot)
	_wire_hand(hand_buttons[0] as UiItemSlot)
	_wire_off_hand(hand_buttons[1] as UiItemSlot)

	# The Shimmer below the figure, its title beside the slots to keep the card short.
	var shimmer_line := HBoxContainer.new()
	shimmer_line.add_theme_constant_override("separation", UiTokens.SPACE_M)
	shimmer_line.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_child(shimmer_line)
	_shimmer_title = _section("Shimmer")
	_shimmer_title.tooltip_text = "Shimmer: weightless, and time stands still inside"
	_shimmer_title.mouse_filter = Control.MOUSE_FILTER_PASS
	shimmer_line.add_child(_shimmer_title)
	_shimmer_row = HBoxContainer.new()
	_shimmer_row.add_theme_constant_override("separation", UiTokens.SPACE_S)
	shimmer_line.add_child(_shimmer_row)

	# Right: filters and search, the pack grid, the tool belt and the load bar.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", UiTokens.SPACE_M)
	body.add_child(right)
	filter_bar = UiFilterBar.new()
	filter_bar.changed.connect(_apply_filter)
	search_box = filter_bar.search_box
	right.add_child(filter_bar)
	_pack_title = Label.new()
	_pack_title.theme_type_variation = &"SectionLabel"
	right.add_child(_pack_title)
	pack_grid = UiItemGrid.new(COLUMNS, VISIBLE_ROWS)
	pack_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(pack_grid)

	var belt_line := HBoxContainer.new()
	belt_line.add_theme_constant_override("separation", UiTokens.SPACE_L)
	right.add_child(belt_line)
	var belt_title := Label.new()
	belt_title.theme_type_variation = &"SectionLabel"
	belt_title.text = "Tool belt"
	belt_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	belt_line.add_child(belt_title)
	_belt_col = HBoxContainer.new()
	_belt_col.add_theme_constant_override("separation", UiTokens.SPACE_M)
	belt_line.add_child(_belt_col)

	weight_bar = UiWeightBar.new()
	right.add_child(weight_bar)
	return body


func _equipment_slot(id: StringName, label: String) -> UiItemSlot:
	var slot := UiItemSlot.new()
	slot.custom_minimum_size = UiTokens.EQUIPMENT_SLOT
	slot.focus_mode = Control.FOCUS_NONE
	slot.empty_label = label
	equipment_buttons[id] = slot
	return slot


static func cell_width() -> float:
	return UiTokens.INVENTORY_SLOT.x + UiTokens.SPACE_S


func bind(p_inventory: Inventory, p_tools: ToolBelt, p_load: CarryLoad = null) -> void:
	tools = p_tools
	carry_load = p_load if p_load != null else CarryLoad.new(p_inventory, p_tools)
	weight_bar.bind(carry_load)
	if inventory == p_inventory:
		refresh()
		return
	if inventory != null:
		if inventory.changed.is_connected(refresh):
			inventory.changed.disconnect(refresh)
		if inventory.shimmer != null and inventory.shimmer.changed.is_connected(refresh):
			inventory.shimmer.changed.disconnect(refresh)
	inventory = p_inventory
	inventory.changed.connect(refresh)
	if inventory.shimmer != null:
		inventory.shimmer.changed.connect(refresh)
	refresh()


func show_page(index: int) -> void:
	# Every page takes the pack page's size, so the window never jumps when switching.
	if _pages[0].visible and _pages[0].size.y > 0.0:
		for i in range(1, _pages.size()):
			_pages[i].custom_minimum_size = _pages[0].size
	for i in _pages.size():
		_pages[i].visible = i == index
		page_tabs[i].set_pressed_no_signal(i == index)
	_title.text = PAGE_TITLES[index]
	_hint.text = PAGE_HINTS[index]
	_hint.remove_theme_color_override("font_color")
	refresh()


func current_page() -> int:
	for i in _pages.size():
		if _pages[i].visible:
			return i
	return 0


var _belt_signature: Array = []


func _belt_sig() -> Array:
	var sig: Array = []
	if tools != null:
		sig.append_array(tools.tools)
		sig.append(tools.selected_index)
	return sig


func _process(_delta: float) -> void:
	if not visible or tools == null:
		return
	# The belt changes without a signal (keys 1-3 select, durability wears); refresh when it does.
	if _belt_sig() != _belt_signature:
		refresh()
	for i in mini(_tool_labels.size(), tools.tools.size()):
		_tool_labels[i].text = _belt_caption(i, tools.tools[i])
	_update_hover_preview()
	_update_compatible_slots()


func refresh() -> void:
	if inventory == null or not visible:
		return
	_belt_signature = _belt_sig()
	_update_level_tab()
	if current_page() != 0:
		hero_page.refresh()
		professions_page.refresh()
		level_up_page.refresh()
		return
	_fill_hands()
	_fill_belt()
	_pack_title.text = "Pack   %d / %d slots" % [inventory.used_slots(), inventory.capacity]
	pack_buttons = pack_grid.show_inventory(inventory, UiItemSlot.Kind.PACK, _wire_slot.bind(inventory, &"pack")).duplicate()
	var shimmer := inventory.shimmer
	_shimmer_title.visible = shimmer != null and shimmer.capacity > 0
	_shimmer_row.visible = _shimmer_title.visible
	shimmer_buttons = _fill(_shimmer_row, shimmer, UiItemSlot.Kind.SHIMMER, &"shimmer") if _shimmer_title.visible else ([] as Array[Button])
	_apply_filter()
	weight_bar.refresh()


## Opens the window on the Level Up page (the level-up notice's button).
func open_level_up() -> void:
	visible = true
	show_page(PAGE_LEVEL_UP)


## "Level up (4)" while points wait to be spent.
func _update_level_tab() -> void:
	var hero := HeroSheet.get_persistent()
	hero.sync_level()
	var waiting := hero.unspent_attribute_points() + hero.unspent_tp()
	page_tabs[PAGE_LEVEL_UP].text = PAGE_TABS[PAGE_LEVEL_UP] + (" (%d)" % waiting if waiting > 0 else "")


func _on_level_up_confirmed() -> void:
	# Strength and Endurance move the carrying capacity.
	if carry_load != null:
		carry_load.refresh_capacity()
	_update_level_tab()


# --- Pack page ------------------------------------------------------------------------------

func _fill_hands() -> void:
	_fill_off_hand()
	var main := hand_buttons[0] as UiItemSlot
	var held := tools.selected() if tools != null else null
	main.item = held.def if held != null else null
	main.qty = 1 if held != null else 0
	main.grade = InventoryFeature.grade_letter({ "item": held.def, "tool": held }) if held != null else &""
	main.equipped = held != null
	main.hint_lines = [HINT_STOW, "» Drag onto the pack to stow"] if held != null else ["» Drag a tool here to take it in hand"]
	main.inspect = _inspect_tool.bind(held) if held != null else Callable()


## Off hand: a torch (R4: a lantern needs no hand, it hangs at the belt and its hotbar button or L
## opens the shutter). Right-click takes the torch off into the pack; drop or right-click a torch
## from the pack to hold it (the held one goes back to the pack). Only a held torch gives light.
func _fill_off_hand() -> void:
	var off := hand_buttons[1] as UiItemSlot
	var worn: ItemDef = tools.off_hand if tools != null else null
	off.item = worn
	off.qty = 1 if worn != null else 0
	off.equipped = worn != null
	if worn != null:
		off.hint_lines = ["Burning" if tools.light_on() else "In the off hand", "» Right-click: put away into the pack"]
	else:
		off.hint_lines = ["» Drag a torch here to hold it", "A lantern needs no hand: put it on the hotbar"]


func _wire_off_hand(slot: UiItemSlot) -> void:
	slot.drop_checker = func(d: ItemDragData) -> bool:
		return d.is_current() and not d.from_belt_source() and ToolBelt.is_hand_light(d.item) and tools != null
	slot.drop_handler = func(d: ItemDragData) -> void: _wear_light(d.inventory, d.index)
	slot.secondary_pressed.connect(func() -> void:
		if tools == null or tools.off_hand == null:
			return
		var item := tools.off_hand
		var blocked := InventoryFeature.equip_blocked_reason(get_tree())
		if blocked != "":
			_say(blocked)
			return
		if inventory.add(item, 1) > 0:
			_say("No room in the pack for the %s." % item.display_name)
			return
		tools.take_off_hand()
		_say("%s stowed" % item.display_name)
		refresh())


func _wear_light(inv: Inventory, index: int) -> void:
	if tools == null or inv == null or index >= inv.slots.size() or inv.slots[index] == null:
		return
	var item: ItemDef = inv.slots[index].item
	var blocked := InventoryFeature.equip_blocked_reason(get_tree())
	if blocked != "":
		_say(blocked)
		return
	if not ToolBelt.is_hand_light(item) or not inv.remove(item, 1):
		return
	var old := tools.wear_off_hand(item)
	if old != null:
		inv.add(old, 1)
	_say("%s in the off hand" % item.display_name)
	refresh()


func _wire_hand(slot: UiItemSlot) -> void:
	slot.drag_provider = func() -> Variant:
		return ItemDragData.from_belt(tools, tools.selected_index, &"hand") if tools != null and tools.selected() != null else null
	slot.drop_checker = func(d: ItemDragData) -> bool: return _can_equip(d)
	slot.drop_handler = func(d: ItemDragData) -> void: _equip(d, -1)
	slot.secondary_pressed.connect(func() -> void:
		if tools != null and tools.selected() != null:
			_stow(tools.selected_index, -1))


func _fill_belt() -> void:
	for c in _belt_col.get_children():
		_belt_col.remove_child(c)
		c.queue_free()
	_tool_labels.clear()
	belt_buttons.clear()
	if tools == null:
		return
	for i in tools.tools.size():
		var t := tools.tools[i]
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		var slot := UiItemSlot.new()
		slot.custom_minimum_size = UiTokens.SMALL_SLOT
		slot.item = t.def
		slot.qty = 1
		slot.grade = InventoryFeature.grade_letter({ "item": t.def, "tool": t })
		slot.equipped = tools.selected() == t
		slot.focus_mode = Control.FOCUS_NONE
		slot.hint_lines = ["» Click: take in hand (key %d)" % (i + 1) if i < 3 else "» Click: take in hand", HINT_STOW]
		slot.inspect = _inspect_tool.bind(t)
		slot.pressed.connect(tools.select.bind(i))
		slot.secondary_pressed.connect(_stow.bind(i, -1))
		slot.drag_provider = ItemDragData.from_belt.bind(tools, i)
		slot.drop_checker = func(d: ItemDragData) -> bool: return _can_equip(d) or (d.from_belt_source() and d.index != i)
		slot.drop_handler = func(d: ItemDragData) -> void:
			if d.from_belt_source():
				_reorder_belt(d.index, i)
			else:
				_equip(d, i)
		cell.add_child(slot)
		belt_buttons.append(slot)
		var detail := Label.new()
		detail.theme_type_variation = &"DenseLabel"
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		detail.custom_minimum_size.x = UiTokens.SMALL_SLOT.x
		detail.text = _belt_caption(i, t)
		cell.add_child(detail)
		_tool_labels.append(detail)
		_belt_col.add_child(cell)
	if tools.tools.is_empty():
		var none := Label.new()
		none.theme_type_variation = &"DenseLabel"
		none.text = "No tools carried. Right-click one in the pack."
		_belt_col.add_child(none)


## Key number and, for tools that wear, durability ("1  180/200").
func _belt_caption(i: int, t: ToolInstance) -> String:
	var key := "%d" % (i + 1) if i < 3 else ""
	if t.def.tool_type == ToolDef.ToolType.PICKAXE:
		return (key + "  " if key != "" else "") + "%d/%d" % [t.durability, t.def.max_durability]
	return key


func _fill(container: Container, inv: Inventory, kind: UiItemSlot.Kind, source: StringName) -> Array[Button]:
	for c in container.get_children():
		container.remove_child(c)
		c.queue_free()
	var out: Array[Button] = []
	for i in inv.capacity:
		var slot := UiItemSlot.new()
		slot.kind = kind
		var stack: Variant = inv.slots[i]
		slot.show_stack(stack)
		slot.grade = InventoryFeature.grade_letter(stack)
		if slot.is_empty():
			slot.focus_mode = Control.FOCUS_NONE
		_wire_slot(slot, i, stack, inv, source)
		container.add_child(slot)
		out.append(slot)
	return out


## Click, right-click, drag, drop, hover and the rich tooltip of pack / Shimmer slot `i`.
func _wire_slot(slot: UiItemSlot, i: int, stack: Variant, inv: Inventory, source: StringName) -> void:
	if not slot.is_empty():
		slot.pressed.connect(_on_slot_pressed.bind(inv, i))
		slot.secondary_pressed.connect(_on_slot_secondary.bind(inv, i))
		var hints := PackedStringArray()
		if InventoryFeature.is_equippable(inv, i):
			hints.append(HINT_EQUIP)
		elif ToolBelt.is_hand_light(inv.slots[i].item):
			hints.append("» Right-click: hold in the off hand")
		elif ToolBelt.is_lantern(inv.slots[i].item):
			var lit: bool = tools != null and tools.lit_lantern(inventory) == inv.slots[i].item
			hints.append("Lit: hangs at the belt" if lit else "Shutter closed")
			hints.append("» Right-click: open or close the shutter (or its hotbar key, or L)")
		hints.append(HINT_DRAG)
		slot.hint_lines = hints
		slot.inspect = _inspect_slot.bind(slot, inv, i)
	slot.drag_provider = ItemDragData.from_slot.bind(source, inv, i)
	slot.drop_checker = _can_drop_on_slot.bind(inv, i)
	slot.drop_handler = _drop_on_slot.bind(inv, i)
	slot.mouse_entered.connect(func() -> void: _hovered = slot)
	slot.mouse_exited.connect(func() -> void:
		if _hovered == slot:
			_hovered = null)


## Tooltip spec for a pack or Shimmer stack: with the tool in hand to compare against and the
## load a click would leave (pack -> Shimmer and back).
func _inspect_slot(slot: UiItemSlot, inv: Inventory, i: int) -> Dictionary:
	if inv == null or i >= inv.slots.size() or inv.slots[i] == null:
		return {}
	var stack: Dictionary = inv.slots[i]
	var in_shimmer := inv != inventory
	var ctx := {
		"weightless": in_shimmer,
		"held": tools.selected() if tools != null else null,
		"load": carry_load,
		"hints": Array(slot.hint_lines),
	}
	if inventory.shimmer != null:
		var dest := inventory if in_shimmer else inventory.shimmer
		var fits: int = int(stack.qty) - _left_after_add(dest, stack)
		ctx.load_delta = (1.0 if in_shimmer else -1.0) * stack.item.weight * fits
		ctx.delta_label = "back in the pack" if in_shimmer else "in the Shimmer"
	return ItemInspection.spec(stack, ctx)


func _inspect_tool(t: ToolInstance) -> Dictionary:
	if t == null:
		return {}
	var held := tools.selected() if tools != null else null
	var ctx := {
		"held": held,
		"load": carry_load,
		"flags": ["In hand"] if held == t else ["On the belt"],
	}
	return ItemInspection.spec({ "item": t.def, "qty": 1, "tool": t }, ctx)


func _on_slot_pressed(inv: Inventory, index: int) -> void:
	if inv == inventory:
		if inventory.shimmer != null:
			inventory.move_stack_to(inventory.shimmer, index)
	else:
		inv.move_stack_to(inventory, index)


func _on_slot_secondary(inv: Inventory, index: int) -> void:
	if inv.slots[index] != null and ToolBelt.is_hand_light(inv.slots[index].item):
		_wear_light(inv, index)
		return
	if inv.slots[index] != null and ToolBelt.is_lantern(inv.slots[index].item):
		if tools != null:
			var lit: bool = tools.toggle_lantern(inventory, inv.slots[index].item)
			_say("%s %s" % [inv.slots[index].item.display_name, "lit" if lit else "shuttered"])
			refresh()
		return
	if not InventoryFeature.is_equippable(inv, index):
		_say("%s can't be held." % inv.slots[index].item.display_name if inv.slots[index] != null else "")
		return
	_equip(ItemDragData.from_slot(&"pack" if inv == inventory else &"shimmer", inv, index), -1)


# --- Drop rules -----------------------------------------------------------------------------

func _can_drop_on_slot(d: ItemDragData, inv: Inventory, index: int) -> bool:
	if not d.is_current():
		return false
	if d.from_belt_source():
		# Stowing a carried tool: needs an empty slot (or room elsewhere when the slot is taken).
		return InventoryFeature.equip_blocked_reason(get_tree()) == "" and inv.free_slots() > 0
	return d.inventory.can_transfer_to_slot(d.index, inv, index)


func _drop_on_slot(d: ItemDragData, inv: Inventory, index: int) -> void:
	if d.from_belt_source():
		_stow(d.index, index, inv)
		return
	d.inventory.transfer_to_slot(d.index, inv, index)


func _can_equip(d: ItemDragData) -> bool:
	return d.is_current() and not d.from_belt_source() and InventoryFeature.is_equippable(d.inventory, d.index) \
			and InventoryFeature.equip_blocked_reason(get_tree()) == ""


func _equip(d: ItemDragData, belt_index: int) -> void:
	if d == null or tools == null:
		return
	var blocked := InventoryFeature.equip_blocked_reason(get_tree())
	if blocked != "":
		_say(blocked)
		return
	var name := d.item.display_name
	var err := InventoryFeature.equip_from_slot(d.inventory, d.index, tools, belt_index)
	_say(err if err != "" else "%s in hand" % name)
	refresh()


func _stow(belt_index: int, at: int, inv: Inventory = null) -> void:
	if tools == null:
		return
	var blocked := InventoryFeature.equip_blocked_reason(get_tree())
	if blocked != "":
		_say(blocked)
		return
	var dest := inv if inv != null else inventory
	var name := tools.tools[belt_index].def.display_name if belt_index < tools.tools.size() else ""
	var err := InventoryFeature.stow_belt_tool(tools, belt_index, dest, at)
	_say(err if err != "" else "%s stowed" % name)
	refresh()


func _reorder_belt(from: int, to: int) -> void:
	var held := tools.selected()
	var t := tools.remove_at(from)
	if t == null:
		return
	tools.insert(t, to, false)
	var keep := tools.index_of(held)
	if keep >= 0:
		tools.selected_index = keep
	refresh()


## One short line under the window (equip results, refusals).
func _say(text: String) -> void:
	if text.is_empty():
		return
	_hint.text = text
	_hint.add_theme_color_override("font_color", UiTokens.GOLD)
	var tree := get_tree()
	if tree != null:
		var shown := text
		tree.create_timer(2.5).timeout.connect(func() -> void:
			if is_instance_valid(_hint) and _hint.text == shown:
				_hint.text = PAGE_HINTS[current_page()]
				_hint.remove_theme_color_override("font_color"))


func hint_text() -> String:
	return _hint.text


## Load preview: during a drag, the change if dropped where the mouse is; otherwise, on hover,
## what a click would do (pack -> Shimmer makes the stack weightless and back).
func _update_hover_preview() -> void:
	var delta := 0.0
	var vp := get_viewport()
	if vp != null and vp.gui_is_dragging():
		var d: Variant = vp.gui_get_drag_data()
		var target := vp.gui_get_hovered_control() as UiItemSlot
		if d is ItemDragData and target != null and target.drop_state > 0 and not d.from_belt_source():
			var dest := inventory.shimmer if target.kind == UiItemSlot.Kind.SHIMMER else inventory
			var to_index := (shimmer_buttons if dest != inventory else pack_buttons).find(target)
			if dest != null and to_index >= 0:
				delta = d.inventory.transfer_weight_delta(d.index, dest, to_index)
	elif _hovered != null and not _hovered.is_empty() and inventory.shimmer != null:
		# What a click would do: the stack (as much as fits) moves to the other container.
		var from_pack: bool = _hovered.kind == UiItemSlot.Kind.PACK
		var src_inv := inventory if from_pack else inventory.shimmer
		var i := (pack_buttons if from_pack else shimmer_buttons).find(_hovered)
		if i >= 0 and src_inv.slots[i] != null:
			var dest := inventory.shimmer if from_pack else inventory
			var fits: int = src_inv.slots[i].qty - _left_after_add(dest, src_inv.slots[i])
			delta = (-1.0 if from_pack else 1.0) * _hovered.item.weight * fits
	weight_bar.set_preview(delta)


## Units of `stack` that would NOT fit in `dest` (without changing anything).
static func _left_after_add(dest: Inventory, stack: Dictionary) -> int:
	if stack.has("tool"):
		return 0 if dest.free_slots() > 0 else 1
	var room := 0
	for s in dest.slots:
		if s == null:
			room += dest.stack_limit(stack.item)
		elif s.item == stack.item and not s.has("tool"):
			room += maxi(0, dest.stack_limit(stack.item) - int(s.qty))
	return maxi(0, int(stack.qty) - room)


## Dims (never hides) stacks the filter bar excludes, so slots keep their places.
func _apply_filter() -> void:
	pack_grid.apply_filter(filter_bar)
	for b in shimmer_buttons:
		var slot := b as UiItemSlot
		slot.filtered = not slot.is_empty() and not filter_bar.matches(slot.item, slot.grade)


## Lights the hand slots that fit what is being dragged, hovered or focused (two-handed gear
## lights both hands).
func _update_compatible_slots() -> void:
	var item: ItemDef = null
	var vp := get_viewport()
	if vp != null and vp.gui_is_dragging():
		var d: Variant = vp.gui_get_drag_data()
		if d is ItemDragData and not d.from_belt_source() and InventoryFeature.is_equippable(d.inventory, d.index):
			item = d.item
	else:
		var probe: UiItemSlot = _hovered
		if probe == null and vp != null:
			probe = vp.gui_get_focus_owner() as UiItemSlot
		if probe != null and not probe.is_empty():
			var from_pack := probe.kind == UiItemSlot.Kind.PACK
			var i := (pack_buttons if from_pack else shimmer_buttons).find(probe)
			if i >= 0 and InventoryFeature.is_equippable(inventory if from_pack else inventory.shimmer, i):
				item = probe.item
	var both: bool = item != null and item.get("two_handed") == true
	var want: Array[StringName] = [&"", &""]
	if item != null:
		want[0] = &"valid"
		if both:
			want[1] = &"valid"
	for h in 2:
		var slot := hand_buttons[h] as UiItemSlot
		if slot.tint != want[h]:
			slot.tint = want[h]


## The hand slots currently lit as compatible (tests and captures).
func compatible_hands() -> Array[int]:
	var out: Array[int] = []
	for h in hand_buttons.size():
		if (hand_buttons[h] as UiItemSlot).tint == &"valid":
			out.append(h)
	return out


func _tool_text(t: ToolInstance) -> String:
	if t == null:
		return ""
	var weight := CarryLoad.format_lb(t.def.weight)
	if t.def.tool_type == ToolDef.ToolType.PICKAXE:
		return "Durability %d / %d   %s" % [t.durability, t.def.max_durability, weight]
	return ("In hand   " if tools != null and tools.selected() == t else "Carried   ") + weight


# --- Pieces ---------------------------------------------------------------------------------

func _tab(text: String, group: ButtonGroup, pressed: bool) -> Button:
	var tab := Button.new()
	tab.text = text
	tab.theme_type_variation = &"TabButton"
	tab.toggle_mode = true
	tab.button_group = group
	tab.button_pressed = pressed
	tab.focus_mode = Control.FOCUS_NONE
	return tab


func _section(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"InkLabel"
	l.add_theme_font_override("font", UiTheme.heading_font())
	l.add_theme_font_size_override("font_size", UiTokens.FONT_SECTION)
	return l


## Gold ink divider under the title (decoration only, ignores the mouse).
func _divider() -> Control:
	var tex := UiTheme.tex("ui_effect_divider_gold")
	if tex == null:
		var line := ColorRect.new()
		line.color = Color(UiTokens.GOLD, 0.5)
		line.custom_minimum_size.y = 2
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return line
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(0, 28)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Placeholder figure behind the equipment (no character art yet): a flat silhouette in faded
## ink with the armour ensemble slot on the chest. Decoration only.
class EquipmentFigure:
	extends VBoxContainer

	func _init() -> void:
		custom_minimum_size = UiTokens.EQUIPMENT_FIGURE
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var ink := Color(UiTokens.TEXT_ON_IVORY_DIM, 0.18)
		var w := size.x
		var h := size.y
		var cx := w * 0.5
		draw_circle(Vector2(cx, h * 0.13), w * 0.14, ink)
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - w * 0.36, h * 0.27), Vector2(cx + w * 0.36, h * 0.27),
			Vector2(cx + w * 0.28, h * 0.62), Vector2(cx - w * 0.28, h * 0.62)]), ink)
		draw_rect(Rect2(cx - w * 0.25, h * 0.62, w * 0.2, h * 0.34), ink)
		draw_rect(Rect2(cx + w * 0.05, h * 0.62, w * 0.2, h * 0.34), ink)
		var font := UiTheme.ui_font(600)
		var fs := UiTokens.FONT_DENSE - 2
		var label := "figure art to come"
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(cx - tw * 0.5, fs), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				Color(UiTokens.TEXT_ON_IVORY_DIM, 0.7))
