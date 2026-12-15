class_name HudInventoryWindow
extends UiFrame
## Rascal's pack in full (Tab or I), in the dark watercolor UI (1920x1080 layout). Two pages:
##
##   Pack       what is in his hands (main and off hand), the tool belt, the three weightless
##              Shimmer slots, the pack grid with filter tabs and search, and the load bar.
##   Character  his attributes and carrying capacity in the display face, and one XP bar per
##              track (combat and every skill, from XpTracks).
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
## Drag data is ItemDragData, so other windows (the hotbar) can accept these drags as they are.

const COLUMNS := 6
const VISIBLE_ROWS := 4
const TOOL_SLOT := Vector2(72, 72)
const HAND_SLOT := Vector2(84, 84)
## Filter tabs: label and the ItemDef categories it shows (empty = everything).
const FILTERS := [
	["All", []],
	["Materials", [ItemDef.Category.MATERIAL]],
	["Tools", [ItemDef.Category.TOOL]],
	["Placeables", [ItemDef.Category.PLACEABLE]],
	["Consumables", [ItemDef.Category.CONSUMABLE]],
]
const HINT_EQUIP := "» Right-click: take in hand"
const HINT_STOW := "» Right-click: stow in the pack"
const HINT_DRAG := "» Drag to move. Click: to the Shimmer and back"

var inventory: Inventory
var tools: ToolBelt
var carry_load: CarryLoad

## Slots, exposed for tests (each is a UiItemSlot, a Button).
var pack_buttons: Array[Button] = []
var shimmer_buttons: Array[Button] = []
var belt_buttons: Array[Button] = []
## Main hand and off hand.
var hand_buttons: Array[Button] = []
var filter_tabs: Array[Button] = []
var page_tabs: Array[Button] = []
var search_box: LineEdit
var close_button: Button
var weight_bar: UiWeightBar
var xp_bars: Array[UiXpBar] = []

var _pages: Array[Control] = []
var _belt_col: VBoxContainer
var _pack_title: Label
var _pack_grid: GridContainer
var _shimmer_title: Label
var _shimmer_row: HBoxContainer
var _filter := 0
var _tool_labels: Array[Label] = []
var _stats_box: GridContainer
var _xp_col: VBoxContainer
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
	var title := Label.new()
	title.text = "Rascal's pack"
	title.theme_type_variation = &"DisplayTitle"
	head.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var page_group := ButtonGroup.new()
	for i in 2:
		var tab := _tab(["Pack", "Character"][i], page_group, i == 0)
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
	var char_page := _build_character_page()
	char_page.visible = false
	col.add_child(char_page)
	_pages.append(char_page)

	_hint = Label.new()
	_hint.theme_type_variation = &"DenseLabel"
	_hint.text = "Drag items to move them.   Click: to the Shimmer and back.   Right-click: equip or stow a tool.   Tab or I closes this."
	col.add_child(_hint)
	visibility_changed.connect(refresh)


func _build_pack_page() -> Control:
	var body := HBoxContainer.new()
	body.name = "PackPage"
	body.add_theme_constant_override("separation", UiTokens.SPACE_XL)

	# Left: hands, tool belt and Shimmer on an ivory card.
	var card := PanelContainer.new()
	card.theme_type_variation = &"IvoryPanel"
	card.custom_minimum_size.x = 380
	body.add_child(card)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", UiTokens.SPACE_S)
	card.add_child(left)
	left.add_child(_section("In hand"))
	var hands := HBoxContainer.new()
	hands.add_theme_constant_override("separation", UiTokens.SPACE_M)
	left.add_child(hands)
	for i in 2:
		var slot := UiItemSlot.new()
		slot.custom_minimum_size = HAND_SLOT
		slot.focus_mode = Control.FOCUS_NONE
		slot.empty_label = ["Main hand", "Off hand"][i]
		hands.add_child(slot)
		hand_buttons.append(slot)
	_wire_hand(hand_buttons[0] as UiItemSlot)
	(hand_buttons[1] as UiItemSlot).hint_lines = ["No off-hand gear exists yet."]
	(hand_buttons[1] as UiItemSlot).unavailable = false

	left.add_child(_section("Tool belt"))
	_belt_col = VBoxContainer.new()
	_belt_col.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	left.add_child(_belt_col)
	_shimmer_title = _section("Shimmer  (weightless)")
	left.add_child(_shimmer_title)
	_shimmer_row = HBoxContainer.new()
	_shimmer_row.add_theme_constant_override("separation", UiTokens.SPACE_S)
	left.add_child(_shimmer_row)

	# Right: filters, search, the pack grid and the load bar.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", UiTokens.SPACE_M)
	body.add_child(right)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	right.add_child(tabs)
	var group := ButtonGroup.new()
	for i in FILTERS.size():
		var tab := _tab(FILTERS[i][0], group, i == 0)
		tab.custom_minimum_size = Vector2(118, UiTokens.TAB_MIN.y)
		tab.pressed.connect(_set_filter.bind(i))
		tabs.add_child(tab)
		filter_tabs.append(tab)
	var row := HBoxContainer.new()
	right.add_child(row)
	_pack_title = Label.new()
	_pack_title.theme_type_variation = &"SectionLabel"
	_pack_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_pack_title)
	search_box = LineEdit.new()
	search_box.placeholder_text = "Search"
	search_box.custom_minimum_size.x = 220
	search_box.clear_button_enabled = true
	search_box.text_changed.connect(func(_t: String) -> void: _apply_filter())
	row.add_child(search_box)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var cell := UiTokens.INVENTORY_SLOT + Vector2(UiTokens.SPACE_S, UiTokens.SPACE_S)
	scroll.custom_minimum_size = Vector2(cell.x * COLUMNS + 16, cell.y * VISIBLE_ROWS)
	right.add_child(scroll)
	_pack_grid = GridContainer.new()
	_pack_grid.columns = COLUMNS
	scroll.add_child(_pack_grid)

	weight_bar = UiWeightBar.new()
	right.add_child(weight_bar)
	return body


func _build_character_page() -> Control:
	var body := HBoxContainer.new()
	body.name = "CharacterPage"
	body.add_theme_constant_override("separation", UiTokens.SPACE_XL)
	var card := PanelContainer.new()
	card.theme_type_variation = &"IvoryPanel"
	card.custom_minimum_size = Vector2(380, 0)
	body.add_child(card)
	var left := VBoxContainer.new()
	card.add_child(left)
	var name_label := Label.new()
	name_label.text = "Rascal"
	name_label.theme_type_variation = &"DisplayInkLabel"
	name_label.add_theme_font_size_override("font_size", UiTokens.FONT_TITLE)
	left.add_child(name_label)
	_stats_box = GridContainer.new()
	_stats_box.columns = 2
	_stats_box.add_theme_constant_override("h_separation", UiTokens.SPACE_XL)
	_stats_box.add_theme_constant_override("v_separation", UiTokens.SPACE_S)
	left.add_child(_stats_box)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size = Vector2(cell_width() * COLUMNS, 0)
	body.add_child(right)
	var t := Label.new()
	t.text = "Experience"
	t.theme_type_variation = &"DisplayTitle"
	t.add_theme_font_size_override("font_size", UiTokens.FONT_SECTION)
	right.add_child(t)
	_xp_col = VBoxContainer.new()
	_xp_col.add_theme_constant_override("separation", UiTokens.SPACE_L)
	right.add_child(_xp_col)
	return body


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
	# Both pages take the pack page's size, so the window never jumps when switching.
	if _pages[0].visible and _pages[0].size.y > 0.0:
		_pages[1].custom_minimum_size.y = _pages[0].size.y
	for i in _pages.size():
		_pages[i].visible = i == index
		page_tabs[i].set_pressed_no_signal(i == index)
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
		_tool_labels[i].text = _tool_text(tools.tools[i])
	_update_hover_preview()


func refresh() -> void:
	if inventory == null or not visible:
		return
	_belt_signature = _belt_sig()
	if current_page() == 1:
		_fill_character()
		return
	_fill_hands()
	_fill_belt()
	_pack_title.text = "Pack   %d / %d slots" % [inventory.used_slots(), inventory.capacity]
	pack_buttons = _fill(_pack_grid, inventory, UiItemSlot.Kind.PACK, &"pack")
	var shimmer := inventory.shimmer
	_shimmer_title.visible = shimmer != null and shimmer.capacity > 0
	_shimmer_row.visible = _shimmer_title.visible
	shimmer_buttons = _fill(_shimmer_row, shimmer, UiItemSlot.Kind.SHIMMER, &"shimmer") if _shimmer_title.visible else ([] as Array[Button])
	_apply_filter()
	weight_bar.refresh()


# --- Pack page ------------------------------------------------------------------------------

func _fill_hands() -> void:
	var main := hand_buttons[0] as UiItemSlot
	var held := tools.selected() if tools != null else null
	main.item = held.def if held != null else null
	main.qty = 1 if held != null else 0
	main.grade = InventoryFeature.grade_letter({ "item": held.def, "tool": held }) if held != null else &""
	main.equipped = held != null
	main.hint_lines = [_tool_text(held), HINT_STOW, "» Drag onto the pack to stow"] if held != null else ["» Drag a tool here to take it in hand"]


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
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", UiTokens.SPACE_M)
		var slot := UiItemSlot.new()
		slot.custom_minimum_size = TOOL_SLOT
		slot.item = t.def
		slot.qty = 1
		slot.grade = InventoryFeature.grade_letter({ "item": t.def, "tool": t })
		slot.equipped = tools.selected() == t
		slot.focus_mode = Control.FOCUS_NONE
		slot.hint_lines = [_tool_text(t), "» Click: take in hand (key %d)" % (i + 1) if i < 3 else "» Click: take in hand", HINT_STOW]
		slot.pressed.connect(tools.select.bind(i))
		slot.secondary_pressed.connect(_stow.bind(i, -1))
		slot.drag_provider = ItemDragData.from_belt.bind(tools, i)
		slot.drop_checker = func(d: ItemDragData) -> bool: return _can_equip(d) or (d.from_belt_source() and d.index != i)
		slot.drop_handler = func(d: ItemDragData) -> void:
			if d.from_belt_source():
				_reorder_belt(d.index, i)
			else:
				_equip(d, i)
		row.add_child(slot)
		belt_buttons.append(slot)
		var info := VBoxContainer.new()
		info.add_theme_constant_override("separation", 0)
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		var name_label := Label.new()
		name_label.theme_type_variation = &"InkLabel"
		name_label.text = ("%d  " % (i + 1) if i < 3 else "") + t.def.display_name
		info.add_child(name_label)
		var detail := Label.new()
		detail.theme_type_variation = &"InkDenseLabel"
		detail.text = _tool_text(t)
		info.add_child(detail)
		_tool_labels.append(detail)
		row.add_child(info)
		_belt_col.add_child(row)
	if tools.tools.is_empty():
		var none := Label.new()
		none.theme_type_variation = &"InkDenseLabel"
		none.text = "No tools carried. Right-click one in the pack."
		_belt_col.add_child(none)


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
		else:
			slot.pressed.connect(_on_slot_pressed.bind(inv, i))
			slot.secondary_pressed.connect(_on_slot_secondary.bind(inv, i))
			var hints := PackedStringArray()
			if stack.has("tool"):
				hints.append(_tool_text(stack.tool))
			if InventoryFeature.is_equippable(inv, i):
				hints.append(HINT_EQUIP)
			hints.append(HINT_DRAG)
			slot.hint_lines = hints
		slot.drag_provider = ItemDragData.from_slot.bind(source, inv, i)
		slot.drop_checker = _can_drop_on_slot.bind(inv, i)
		slot.drop_handler = _drop_on_slot.bind(inv, i)
		slot.mouse_entered.connect(func() -> void: _hovered = slot)
		slot.mouse_exited.connect(func() -> void:
			if _hovered == slot:
				_hovered = null)
		container.add_child(slot)
		out.append(slot)
	return out


func _on_slot_pressed(inv: Inventory, index: int) -> void:
	if inv == inventory:
		if inventory.shimmer != null:
			inventory.move_stack_to(inventory.shimmer, index)
	else:
		inv.move_stack_to(inventory, index)


func _on_slot_secondary(inv: Inventory, index: int) -> void:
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
				_hint.text = "Drag items to move them.   Click: to the Shimmer and back.   Right-click: equip or stow a tool.   Tab or I closes this."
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


func _set_filter(index: int) -> void:
	_filter = index
	_apply_filter()


## Dims (never hides) stacks the filter or search excludes, so slots keep their places.
func _apply_filter() -> void:
	var cats: Array = FILTERS[_filter][1]
	var needle := search_box.text.strip_edges().to_lower()
	for b in pack_buttons + shimmer_buttons:
		var slot := b as UiItemSlot
		if slot.is_empty():
			slot.filtered = false
			continue
		var hit := cats.is_empty() or slot.item.category in cats
		if hit and not needle.is_empty():
			hit = slot.item.display_name.to_lower().contains(needle)
		slot.filtered = not hit


func _tool_text(t: ToolInstance) -> String:
	if t == null:
		return ""
	var weight := CarryLoad.format_lb(t.def.weight)
	if t.def.tool_type == ToolDef.ToolType.PICKAXE:
		return "Durability %d / %d   %s" % [t.durability, t.def.max_durability, weight]
	return ("In hand   " if tools != null and tools.selected() == t else "Carried   ") + weight


# --- Character page -------------------------------------------------------------------------

func _fill_character() -> void:
	for c in _stats_box.get_children():
		_stats_box.remove_child(c)
		c.queue_free()
	var hero := HeroSheet.get_persistent()
	var rows := [
		["Level", str(hero.progression.level())],
		["Strength", _attr(hero.str_attr)],
		["Endurance", _attr(hero.end_attr)],
		["Dexterity", _attr(hero.dex_attr)],
		["Intellect", _attr(hero.int_attr)],
		["Skill", _attr(hero.skl_attr)],
		["Health", str(hero.max_hp())],
		["Carrying", CarryLoad.format_lb(carry_load.capacity) if carry_load != null else "-"],
	]
	for r: Array in rows:
		var k := Label.new()
		k.text = r[0]
		k.theme_type_variation = &"DisplayInkLabel"
		k.add_theme_color_override("font_color", UiTokens.TEXT_ON_IVORY_DIM)
		_stats_box.add_child(k)
		var v := Label.new()
		v.text = r[1]
		v.theme_type_variation = &"DisplayInkLabel"
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_stats_box.add_child(v)
	var tracks := XpTracks.all()
	while xp_bars.size() < tracks.size():
		var b := UiXpBar.new()
		_xp_col.add_child(b)
		xp_bars.append(b)
	for i in xp_bars.size():
		xp_bars[i].visible = i < tracks.size()
		if i < tracks.size():
			xp_bars[i].show_track(tracks[i])


static func _attr(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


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
