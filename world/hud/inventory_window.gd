class_name HudInventoryWindow
extends UiFrame
## Rascal's pack in full (Tab or I), in the dark watercolor UI (UI pilot, 1920x1080 layout):
## carried tools with their durability, the three weightless Shimmer slots, and the pack as a
## scrolling grid of ivory slots with filter tabs and a search box.
##
## Clicking a pack stack moves it into the Shimmer; clicking a Shimmer stack moves it back. That is
## all the handling the prototype has; weight, bags, equipment and the real Shimmer rules belong to
## the inventory design (INVENTORY_DESIGN.md) and are not invented here. The grid shows the pack's
## current slots; it scrolls, so nothing about its capacity comes from the art.

const COLUMNS := 6
const VISIBLE_ROWS := 4
## Filter tabs: label and the ItemDef categories it shows (empty = everything).
const FILTERS := [
	["All", []],
	["Materials", [ItemDef.Category.MATERIAL]],
	["Tools", [ItemDef.Category.TOOL]],
	["Placeables", [ItemDef.Category.PLACEABLE]],
	["Consumables", [ItemDef.Category.CONSUMABLE]],
]

var inventory: Inventory
var tools: ToolBelt

## Slots, exposed for tests (each is a UiItemSlot, a Button).
var pack_buttons: Array[Button] = []
var shimmer_buttons: Array[Button] = []
var filter_tabs: Array[Button] = []
var search_box: LineEdit
var close_button: Button

var _tools_col: VBoxContainer
var _pack_title: Label
var _pack_grid: GridContainer
var _shimmer_title: Label
var _shimmer_row: HBoxContainer
var _filter := 0
var _tool_labels: Array[Label] = []


func _init() -> void:
	super()
	name = "InventoryWindow"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_L)
	add_child(col)

	# Title row.
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "Rascal's pack"
	title.theme_type_variation = &"HeadingLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	close_button = Button.new()
	close_button.text = "Close"
	close_button.theme_type_variation = &"SecondaryButton"
	close_button.custom_minimum_size = UiTokens.BUTTON_MIN
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(func() -> void: visible = false)
	head.add_child(close_button)
	col.add_child(_divider())

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", UiTokens.SPACE_XL)
	col.add_child(body)

	# Left: tools and Shimmer on an ivory card.
	var card := PanelContainer.new()
	card.theme_type_variation = &"IvoryPanel"
	card.custom_minimum_size.x = 360
	body.add_child(card)
	var left := VBoxContainer.new()
	card.add_child(left)
	left.add_child(_section("Tools", true))
	_tools_col = VBoxContainer.new()
	_tools_col.add_theme_constant_override("separation", UiTokens.SPACE_S)
	left.add_child(_tools_col)
	_shimmer_title = _section("Shimmer  (weightless)", true)
	left.add_child(_shimmer_title)
	_shimmer_row = HBoxContainer.new()
	_shimmer_row.add_theme_constant_override("separation", UiTokens.SPACE_S)
	left.add_child(_shimmer_row)

	# Right: filters, search and the pack grid.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	right.add_child(tabs)
	var group := ButtonGroup.new()
	for i in FILTERS.size():
		var tab := Button.new()
		tab.text = FILTERS[i][0]
		tab.theme_type_variation = &"TabButton"
		tab.toggle_mode = true
		tab.button_group = group
		tab.button_pressed = i == 0
		tab.focus_mode = Control.FOCUS_NONE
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

	var hint := Label.new()
	hint.theme_type_variation = &"DenseLabel"
	hint.text = "Click a stack to move it between the pack and the Shimmer.   Tab or I closes this."
	col.add_child(hint)
	visibility_changed.connect(refresh)


func bind(p_inventory: Inventory, p_tools: ToolBelt) -> void:
	tools = p_tools
	if inventory == p_inventory:
		refresh()
		return
	inventory = p_inventory
	inventory.changed.connect(refresh)
	if inventory.shimmer != null:
		inventory.shimmer.changed.connect(refresh)
	refresh()


func _process(_delta: float) -> void:
	# Tool durability changes without a signal; only worth polling while open.
	if visible and tools != null:
		for i in mini(_tool_labels.size(), tools.tools.size()):
			_tool_labels[i].text = _tool_text(tools.tools[i])


func refresh() -> void:
	if inventory == null or not visible:
		return
	_fill_tools()
	_pack_title.text = "Pack   %d / %d slots" % [inventory.used_slots(), inventory.capacity]
	pack_buttons = _fill(_pack_grid, inventory, UiItemSlot.Kind.PACK, _on_pack_pressed)
	var shimmer := inventory.shimmer
	_shimmer_title.visible = shimmer != null and shimmer.capacity > 0
	_shimmer_row.visible = _shimmer_title.visible
	shimmer_buttons = _fill(_shimmer_row, shimmer, UiItemSlot.Kind.SHIMMER, _on_shimmer_pressed) if _shimmer_title.visible else ([] as Array[Button])
	_apply_filter()


func _fill_tools() -> void:
	for c in _tools_col.get_children():
		_tools_col.remove_child(c)
		c.queue_free()
	_tool_labels.clear()
	if tools == null:
		return
	for t in tools.tools:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", UiTokens.SPACE_M)
		var slot := UiItemSlot.new()
		slot.custom_minimum_size = Vector2(72, 72)
		slot.item = t.def
		slot.qty = 1
		slot.equipped = tools.selected() == t
		slot.focus_mode = Control.FOCUS_NONE
		row.add_child(slot)
		var info := VBoxContainer.new()
		info.add_theme_constant_override("separation", 0)
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		var name_label := Label.new()
		name_label.theme_type_variation = &"InkLabel"
		name_label.text = t.def.display_name
		info.add_child(name_label)
		var detail := Label.new()
		detail.theme_type_variation = &"InkDenseLabel"
		detail.text = _tool_text(t)
		info.add_child(detail)
		_tool_labels.append(detail)
		row.add_child(info)
		_tools_col.add_child(row)


func _fill(container: Container, inv: Inventory, kind: UiItemSlot.Kind, pressed: Callable) -> Array[Button]:
	for c in container.get_children():
		container.remove_child(c)
		c.queue_free()
	var out: Array[Button] = []
	for i in inv.capacity:
		var slot := UiItemSlot.new()
		slot.kind = kind
		slot.show_stack(inv.slots[i])
		if slot.is_empty():
			slot.focus_mode = Control.FOCUS_NONE
		else:
			slot.pressed.connect(pressed.bind(i))
		container.add_child(slot)
		out.append(slot)
	return out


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
	if t.def.tool_type == ToolDef.ToolType.PICKAXE:
		return "Durability %d / %d" % [t.durability, t.def.max_durability]
	return "Selected" if tools != null and tools.selected() == t else "Carried"


func _section(text: String, on_ivory: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"InkLabel" if on_ivory else &"SectionLabel"
	if on_ivory:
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


func _on_pack_pressed(index: int) -> void:
	if inventory.shimmer != null:
		inventory.move_stack_to(inventory.shimmer, index)


func _on_shimmer_pressed(index: int) -> void:
	inventory.shimmer.move_stack_to(inventory, index)
