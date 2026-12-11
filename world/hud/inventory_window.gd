class_name HudInventoryWindow
extends PanelContainer
## The minimal inventory in full (Tab or I): carried tools, every pack slot with its quantity and
## the weightless Shimmer slots. Clicking a pack stack moves it into the Shimmer; clicking a
## Shimmer stack moves it back. That is all the inventory handling the mining prototype needs;
## weight, bags and real Shimmer rules belong to the later inventory design.

const SLOT_SIZE := Vector2(122, 50)
const COLUMNS := 6

var inventory: Inventory
var tools: ToolBelt

var _tools_row: HBoxContainer
var _pack_title: Label
var _pack_grid: GridContainer
var _shimmer_title: Label
var _shimmer_grid: GridContainer
## Slot buttons, exposed for tests.
var pack_buttons: Array[Button] = []
var shimmer_buttons: Array[Button] = []


func _init() -> void:
	name = "InventoryWindow"
	add_theme_stylebox_override("panel", Hud.panel_style(Color(0.09, 0.08, 0.11, 0.95), 14))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	col.add_child(Hud.make_label("Rascal's pack", 18))
	col.add_child(Hud.make_label("Tools", 13, Hud.TEXT_DIM))
	_tools_row = HBoxContainer.new()
	_tools_row.add_theme_constant_override("separation", 6)
	col.add_child(_tools_row)
	_pack_title = Hud.make_label("Pack", 13, Hud.TEXT_DIM)
	col.add_child(_pack_title)
	_pack_grid = GridContainer.new()
	_pack_grid.columns = COLUMNS
	col.add_child(_pack_grid)
	_shimmer_title = Hud.make_label("Shimmer (weightless)", 13, Color(0.75, 0.85, 1.0))
	col.add_child(_shimmer_title)
	_shimmer_grid = GridContainer.new()
	_shimmer_grid.columns = COLUMNS
	col.add_child(_shimmer_grid)
	col.add_child(Hud.make_label(
			"Click a stack to move it between the pack and the Shimmer. Tab or I closes this.", 12, Hud.TEXT_DIM))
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
		for i in _tools_row.get_child_count():
			if i < tools.tools.size():
				(_tools_row.get_child(i) as Label).text = _tool_text(tools.tools[i])


func refresh() -> void:
	if inventory == null or not visible:
		return
	for c in _tools_row.get_children():
		_tools_row.remove_child(c)
		c.queue_free()
	if tools != null:
		for t in tools.tools:
			_tools_row.add_child(Hud.make_label(_tool_text(t), 14))
	_pack_title.text = "Pack  %d/%d slots" % [inventory.used_slots(), inventory.capacity]
	pack_buttons = _fill(_pack_grid, inventory, _on_pack_pressed)
	var shimmer := inventory.shimmer
	_shimmer_title.visible = shimmer != null and shimmer.capacity > 0
	_shimmer_grid.visible = _shimmer_title.visible
	shimmer_buttons = _fill(_shimmer_grid, shimmer, _on_shimmer_pressed) if _shimmer_title.visible else ([] as Array[Button])


func _fill(grid: GridContainer, inv: Inventory, pressed: Callable) -> Array[Button]:
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	var out: Array[Button] = []
	for i in inv.capacity:
		var slot: Variant = inv.slots[i]
		var b := Button.new()
		Hud.style_button(b, 12)
		b.custom_minimum_size = SLOT_SIZE
		b.clip_text = true
		if slot == null:
			b.text = ""
			b.disabled = true
		else:
			b.text = "%s\nx%d" % [slot.item.display_name, slot.qty]
			var stripe := ColorRect.new()
			stripe.color = slot.item.placeholder_color
			stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stripe.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
			stripe.offset_right = 5
			b.add_child(stripe)
			b.pressed.connect(pressed.bind(i))
		grid.add_child(b)
		out.append(b)
	return out


func _tool_text(t: ToolInstance) -> String:
	if t.def.tool_type == ToolDef.ToolType.PICKAXE:
		return "%s  %d/%d    " % [t.def.display_name, t.durability, t.def.max_durability]
	return t.def.display_name + "    "


func _on_pack_pressed(index: int) -> void:
	if inventory.shimmer != null:
		inventory.move_stack_to(inventory.shimmer, index)


func _on_shimmer_pressed(index: int) -> void:
	inventory.shimmer.move_stack_to(inventory, index)
