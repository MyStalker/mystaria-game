class_name HomeStorageWindow
extends UiFrame
## Home storage in the attic (N04; PROGRESSION_RECOVERY_DESIGN "Home": basic workshop and storage
## from the start). Opens over the attic when the storage chest is chosen: Rascal's pack beside
## the workshop rack, the storage the workshop already has (CraftWorkshop.rack: crafting tools,
## and finished pieces that did not fit in the pack; crafting draws from it). Built on S05's
## shared pieces (UiFilterBar, UiItemGrid, ItemInspection tooltips, UiWeightBar).
##
##   Storage
##   [filters ............................................ search]
##   Pack   12 / 24 slots              Workshop rack   9 / 40 slots
##   [grid]                            [grid]
##   [load bar]
##   (hint line)                                                  [Close]
##
## Moves (Stalker, 2026-12-15: drag and drop, right click, shift + right click, both ways):
##   drag onto a slot      Inventory.transfer_to_slot (move, top up or swap)
##   right click           one item across (move_units)
##   shift + right click   the whole stack across (Inventory.move_stack_to)
##   left click            the whole stack across, as before
## The rack has no weight limit and never counts toward the carried load (only its 40 slots
## bound it); the load bar shows what moving things there takes off. Tools carried
## for the overworld (pickaxe, shovel: stacks holding a ToolInstance) stay in the pack, where the
## belt, repairs and the load see them.
##
## Not built (no system yet): the shop's near-infinite shared storage, bulk deposit with its
## protections and keep quantities (S07 left them out: no rules yet), timed-goods warnings.

signal closed

const COLUMNS := 6
const VISIBLE_ROWS := 3
const HINT_CLICK_PACK := "» Right click: put one in storage. Shift + right click: the stack. Drag: move to a slot"
const HINT_CLICK_RACK := "» Right click: take one into the pack. Shift + right click: the stack. Drag: move to a slot"
const TOOL_STAYS := "Tools you carry stay in the pack."
const DEFAULT_HINT := "Drag a stack onto a slot. Right click moves one; shift + right click moves the stack."

var inventory: Inventory
var rack: Inventory
var carry_load: CarryLoad
var filter_bar: UiFilterBar
var pack_grid: UiItemGrid
var rack_grid: UiItemGrid
var weight_bar: UiWeightBar
var close_button: Button
var pack_buttons: Array[Button] = []
var rack_buttons: Array[Button] = []

var _pack_title: Label
var _rack_title: Label
var _hint: Label


func _init() -> void:
	super(false)
	name = "StorageWindow"
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	# A little above the middle, clear of the vitals in the bottom-left corner.
	offset_top -= UiTokens.HOME_OVERLAY_LIFT
	offset_bottom -= UiTokens.HOME_OVERLAY_LIFT
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTokens.SPACE_M)
	add_child(col)
	var title := Label.new()
	title.text = "Storage"
	title.theme_type_variation = &"HeadingLabel"
	col.add_child(title)
	filter_bar = UiFilterBar.new()
	filter_bar.changed.connect(_apply_filter)
	col.add_child(filter_bar)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", UiTokens.SPACE_XL)
	col.add_child(body)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", UiTokens.SPACE_S)
	body.add_child(left)
	_pack_title = _section_label()
	left.add_child(_pack_title)
	pack_grid = UiItemGrid.new(COLUMNS, VISIBLE_ROWS)
	pack_grid.name = "PackGrid"
	left.add_child(pack_grid)
	weight_bar = UiWeightBar.new()
	left.add_child(weight_bar)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", UiTokens.SPACE_S)
	body.add_child(right)
	_rack_title = _section_label()
	_rack_title.tooltip_text = "Home storage (the workshop rack): no weight limit, and none of it counts toward what you carry. Crafting draws from it, and finished pieces that don't fit in the pack wait here."
	_rack_title.mouse_filter = Control.MOUSE_FILTER_PASS
	right.add_child(_rack_title)
	rack_grid = UiItemGrid.new(COLUMNS, VISIBLE_ROWS)
	rack_grid.name = "RackGrid"
	right.add_child(rack_grid)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", UiTokens.SPACE_M)
	col.add_child(foot)
	_hint = Label.new()
	_hint.name = "Hint"
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.add_theme_color_override("font_color", UiTokens.TEXT_DIM)
	_hint.text = DEFAULT_HINT
	foot.add_child(_hint)
	close_button = Button.new()
	close_button.name = "CloseButton"
	close_button.text = "Close"
	close_button.theme_type_variation = &"SecondaryButton"
	close_button.custom_minimum_size = UiTokens.BUTTON_MIN
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	foot.add_child(close_button)


func open(p_inventory: Inventory, p_rack: Inventory, p_load: CarryLoad = null) -> void:
	_unbind()
	inventory = p_inventory
	rack = p_rack
	carry_load = p_load
	weight_bar.visible = carry_load != null
	if carry_load != null:
		weight_bar.bind(carry_load)
	for inv in [inventory, rack]:
		if inv != null and not inv.changed.is_connected(refresh):
			inv.changed.connect(refresh)
	visible = true
	refresh()


func close() -> void:
	if not visible:
		return
	visible = false
	_unbind()
	closed.emit()


func refresh() -> void:
	if not visible or inventory == null or rack == null:
		return
	_pack_title.text = "Pack   %d / %d slots" % [inventory.used_slots(), inventory.capacity]
	_rack_title.text = "Storage   %d / %d slots · no weight limit" % [rack.used_slots(), rack.capacity]
	pack_buttons = pack_grid.show_inventory(inventory, UiItemSlot.Kind.PACK, _wire_slot.bind(inventory)).duplicate()
	rack_buttons = rack_grid.show_inventory(rack, UiItemSlot.Kind.PACK, _wire_slot.bind(rack)).duplicate()
	_apply_filter()
	if carry_load != null:
		weight_bar.refresh()


## Click: the whole stack to the other side (as much as fits). Returns units moved.
func move_across(from: Inventory, index: int) -> int:
	if from == null or index < 0 or index >= from.capacity or from.slots[index] == null:
		return 0
	var to := rack if from == inventory else inventory
	if from == inventory and from.slots[index].has("tool"):
		_say(TOOL_STAYS)
		return 0
	var name_text: String = from.slots[index].item.display_name
	var moved := from.move_stack_to(to, index)
	if moved <= 0:
		_say("No room %s." % ("in storage" if to == rack else "in the pack"))
	else:
		_say("%s x%d %s." % [name_text, moved, "put in storage" if to == rack else "taken into the pack"])
	return moved


## Right click: one item across. Shift + right click: the whole stack. Returns units moved.
func right_click(from: Inventory, index: int, whole_stack: bool) -> int:
	return move_across(from, index) if whole_stack else move_units(from, index, 1)


## Moves up to `qty` units of the stack in `index` to the other side (as many as fit). A tool
## moves whole (it never stacks). Returns units moved.
func move_units(from: Inventory, index: int, qty: int) -> int:
	if from == null or index < 0 or index >= from.capacity or from.slots[index] == null or qty <= 0:
		return 0
	var stack: Dictionary = from.slots[index]
	if stack.has("tool") or int(stack.qty) <= qty:
		return move_across(from, index)
	var to := rack if from == inventory else inventory
	var item: ItemDef = stack.item
	var moved := qty - to.add(item, qty)
	if moved <= 0:
		_say("No room %s." % ("in storage" if to == rack else "in the pack"))
		return 0
	stack.qty = int(stack.qty) - moved
	from.changed.emit()
	_say("%s x%d %s." % [item.display_name, moved, "put in storage" if to == rack else "taken into the pack"])
	return moved


func hint_text() -> String:
	return _hint.text


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if visible and carry_load != null:
		weight_bar.set_preview(_preview_delta())


# --- Slots ----------------------------------------------------------------------------------------

func _wire_slot(slot: UiItemSlot, i: int, stack: Variant, inv: Inventory) -> void:
	if stack != null:
		slot.pressed.connect(func() -> void: move_across(inv, i))
		# Right click reads shift from the click itself (gui_input comes before the slot's own
		# handling, which accepts the event).
		slot.gui_input.connect(func(ev: InputEvent) -> void:
			var mb := ev as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
				right_click(inv, i, mb.shift_pressed))
		slot.hint_lines = PackedStringArray([HINT_CLICK_PACK if inv == inventory else HINT_CLICK_RACK])
		slot.inspect = _inspect.bind(slot, inv, i)
	slot.drag_provider = ItemDragData.from_slot.bind(&"pack" if inv == inventory else &"rack", inv, i)
	slot.drop_checker = _can_drop.bind(inv, i)
	slot.drop_handler = _drop.bind(inv, i)


func _can_drop(d: ItemDragData, inv: Inventory, index: int) -> bool:
	if d == null or not d.is_current() or d.from_belt_source() or d.inventory not in [inventory, rack]:
		return false
	if inv == rack and d.inventory == inventory and d.tool != null:
		return false
	# A swap would bring a carried tool from the pack onto the rack too.
	var dst: Variant = inv.slots[index]
	if d.inventory == rack and inv == inventory and dst != null and dst.has("tool"):
		return false
	return d.inventory.can_transfer_to_slot(d.index, inv, index)


func _drop(d: ItemDragData, inv: Inventory, index: int) -> void:
	if _can_drop(d, inv, index):
		d.inventory.transfer_to_slot(d.index, inv, index)


func _inspect(slot: UiItemSlot, inv: Inventory, i: int) -> Dictionary:
	if inv == null or i >= inv.slots.size() or inv.slots[i] == null:
		return {}
	var stack: Dictionary = inv.slots[i]
	var ctx := { "load": carry_load, "hints": Array(slot.hint_lines) }
	if inv == rack:
		ctx.flags = ["In home storage"]
	if not stack.has("tool"):
		var dest := rack if inv == inventory else inventory
		var fits: int = int(stack.qty) - _left_after_add(dest, stack)
		ctx.load_delta = (-1.0 if inv == inventory else 1.0) * stack.item.weight * fits
		ctx.delta_label = "in storage" if inv == inventory else "in the pack"
	return ItemInspection.spec(stack, ctx)


## Load preview: during a drag, the change if dropped on the hovered slot.
func _preview_delta() -> float:
	var vp := get_viewport()
	if vp == null or not vp.gui_is_dragging():
		return 0.0
	var d: Variant = vp.gui_get_drag_data()
	var target := vp.gui_get_hovered_control() as UiItemSlot
	if not (d is ItemDragData) or target == null or target.drop_state <= 0:
		return 0.0
	var dest := inventory if pack_buttons.has(target) else (rack if rack_buttons.has(target) else null)
	if dest == null or d.inventory == dest:
		return 0.0
	var to_index := (pack_buttons if dest == inventory else rack_buttons).find(target)
	var src: Dictionary = d.inventory.slots[d.index]
	var dst: Variant = dest.slots[to_index]
	var out_w: float = src.item.weight * int(src.qty)
	var in_w: float = dst.item.weight * int(dst.qty) if dst != null and dst.item != src.item else 0.0
	if dst != null and dst.item == src.item:
		out_w = src.item.weight * mini(int(src.qty), dest.stack_limit(src.item) - int(dst.qty))
	# Into the pack adds weight; onto the rack takes it off.
	return (out_w - in_w) if dest == inventory else (in_w - out_w)


func _apply_filter() -> void:
	pack_grid.apply_filter(filter_bar)
	rack_grid.apply_filter(filter_bar)


func _say(text: String) -> void:
	_hint.text = text
	_hint.add_theme_color_override("font_color", UiTokens.WARNING if text == TOOL_STAYS or text.begins_with("No room") else UiTokens.TEXT)


func _unbind() -> void:
	for inv in [inventory, rack]:
		if inv != null and inv.changed.is_connected(refresh):
			inv.changed.disconnect(refresh)


## Units of `stack` that would not fit in `dest` (changes nothing).
static func _left_after_add(dest: Inventory, stack: Dictionary) -> int:
	var room := 0
	for s in dest.slots:
		if s == null:
			room += dest.stack_limit(stack.item)
		elif s.item == stack.item and not s.has("tool"):
			room += maxi(0, dest.stack_limit(stack.item) - int(s.qty))
	return maxi(0, int(stack.qty) - room)


func _section_label() -> Label:
	var l := Label.new()
	l.theme_type_variation = &"SectionLabel"
	return l
