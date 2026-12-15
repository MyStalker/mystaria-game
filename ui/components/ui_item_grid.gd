class_name UiItemGrid
extends ScrollContainer
## A scrollable grid of UiItemSlots over a list of stacks: the pack, the shop's lists, storage and
## crafting inputs all use it. The grid only shows; its owner wires each slot (click, drag, drop,
## tooltip) through the `configure` callable it passes to show_inventory / show_stacks.
##
## Filtering dims excluded slots (UiItemSlot.filtered) rather than hiding them, so stacks keep
## their places; pass a UiFilterBar to apply_filter.

## Slots in the order of the stacks shown (each a UiItemSlot).
var slots: Array[Button] = []
var columns := 6:
	set(v):
		columns = maxi(1, v)
		if _grid != null:
			_grid.columns = columns
		_fit()
var visible_rows := 4:
	set(v):
		visible_rows = maxi(1, v)
		_fit()
var slot_size := UiTokens.INVENTORY_SLOT:
	set(v):
		slot_size = v
		_fit()

var _grid: GridContainer


func _init(p_columns: int = 6, p_visible_rows: int = 4, p_slot_size: Vector2 = UiTokens.INVENTORY_SLOT) -> void:
	name = "ItemGrid"
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", UiTokens.SPACE_S)
	_grid.add_theme_constant_override("v_separation", UiTokens.SPACE_S)
	add_child(_grid)
	columns = p_columns
	visible_rows = p_visible_rows
	slot_size = p_slot_size


func _fit() -> void:
	var cell := slot_size + Vector2(UiTokens.SPACE_S, UiTokens.SPACE_S)
	custom_minimum_size = Vector2(cell.x * columns + UiTokens.SPACE_L, cell.y * visible_rows)


## One slot per inventory slot (empty ones included). configure(slot, index, stack_or_null).
func show_inventory(inv: Inventory, kind: UiItemSlot.Kind, configure: Callable = Callable()) -> Array[Button]:
	return show_stacks(inv.slots if inv != null else [], kind, configure)


## One slot per entry of `stacks` (a stack Dictionary or null). configure(slot, index, stack).
func show_stacks(stacks: Array, kind: UiItemSlot.Kind, configure: Callable = Callable()) -> Array[Button]:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	slots.clear()
	for i in stacks.size():
		var slot := UiItemSlot.new()
		slot.kind = kind
		slot.custom_minimum_size = slot_size
		var stack: Variant = stacks[i]
		slot.show_stack(stack)
		slot.grade = InventoryFeature.grade_letter(stack)
		if slot.is_empty():
			slot.focus_mode = Control.FOCUS_NONE
		if configure.is_valid():
			configure.call(slot, i, stack)
		_grid.add_child(slot)
		slots.append(slot)
	return slots


## Dims the slots `bar` excludes; empty slots are never dimmed.
func apply_filter(bar: UiFilterBar) -> void:
	for b in slots:
		var slot := b as UiItemSlot
		slot.filtered = not slot.is_empty() and bar != null and not bar.matches(slot.item, slot.grade)


## How many shown stacks pass `bar`.
func count_matching(bar: UiFilterBar) -> int:
	var n := 0
	for b in slots:
		var slot := b as UiItemSlot
		if not slot.is_empty() and (bar == null or bar.matches(slot.item, slot.grade)):
			n += 1
	return n
