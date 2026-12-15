class_name Inventory
extends RefCounted
## Slot inventory. Each slot holds one item type up to its max_stack. Bags and the full Shimmer
## rules are still deferred (INVENTORY_DESIGN.md); weight is tracked here and turned into
## encumbrance by CarryLoad.
##
## A slot is a Dictionary { "item": ItemDef, "qty": int } with an optional "tool": ToolInstance
## for a tool stowed in the pack (its durability and grade travel with it; it never stacks).
##
## Shimmer: `shimmer` is a second, small Inventory (three weightless slots at the start, per
## GAME_VISION.md). It is only a representation: nothing is collected into it automatically (new
## items go to the pack, and a full pack drops ore on the floor). The player moves whole stacks in
## and out with move_stack_to(). Things in the Shimmer still count as carried: count() includes
## them and remove() takes from them once the pack runs out. How Shimmer slots really behave is
## left to the detailed inventory design.

signal changed

const CONFIG_PATH := "res://data/config/inventory.tres"

var capacity: int
## Array of { "item": ItemDef, "qty": int } dictionaries, or null for an empty slot.
var slots: Array = []
## The weightless Shimmer slots carried alongside the pack; null on the Shimmer itself and on
## bare inventories made with Inventory.new().
var shimmer: Inventory
## Largest stack per slot by ItemDef.Category, on top of each item's own max_stack. Empty for the
## pack; the Shimmer gets the prototype limits from INVENTORY_DESIGN.md (inventory.tres).
var stack_caps: Dictionary = {}
## Weightless container (the Shimmer): weight() is always 0 here.
var weightless := false
## Most weight voluntary collection may bring the pack to (CarryLoad sets it to the "no more
## collection" threshold, 150% of capacity). INF means no limit. Only collect() honours it;
## add() is for deliberate transfers (crafting output, purchases, refunds) and never refuses
## because of weight.
var collect_weight_limit := INF


func _init(p_capacity: int = 12) -> void:
	capacity = p_capacity
	slots.resize(capacity)


## Rascal's starting pack with its Shimmer slots, sized by data/config/inventory.tres.
static func starting_pack() -> Inventory:
	var config: InventoryConfig = load(CONFIG_PATH)
	var pack := Inventory.new(config.pack_slots)
	pack.shimmer = Inventory.new(config.shimmer_slots)
	pack.shimmer.weightless = true
	pack.shimmer.stack_caps = {
		ItemDef.Category.MATERIAL: config.shimmer_material_stack,
		ItemDef.Category.CONSUMABLE: config.shimmer_consumable_stack,
		ItemDef.Category.TOOL: config.shimmer_large_item_stack,
		ItemDef.Category.PLACEABLE: config.shimmer_large_item_stack,
	}
	return pack


## How many of `item` one slot here can hold.
func stack_limit(item: ItemDef) -> int:
	return maxi(1, mini(item.max_stack, int(stack_caps.get(item.category, item.max_stack))))


## Changes the number of slots. Stacks are packed to the front first; the pack never shrinks
## below the slots in use, so nothing is lost. Returns the capacity actually set.
func set_capacity(p_capacity: int) -> int:
	var kept := slots.filter(func(s: Variant) -> bool: return s != null)
	capacity = maxi(maxi(p_capacity, 1), kept.size())
	slots = kept
	slots.resize(capacity)
	changed.emit()
	return capacity


## Moves the whole stack in slot `index` into `other` (as much as fits, so a stack bigger than the
## Shimmer's limit leaves the rest behind). Returns units moved.
func move_stack_to(other: Inventory, index: int) -> int:
	if other == null or index < 0 or index >= capacity or slots[index] == null:
		return 0
	var slot: Dictionary = slots[index]
	if slot.has("tool"):
		var free := other.slots.find(null)
		if free < 0:
			return 0
		other.slots[free] = slot
		slots[index] = null
		changed.emit()
		other.changed.emit()
		return 1
	var left := other.add(slot.item, slot.qty)
	var moved: int = slot.qty - left
	if moved <= 0:
		return 0
	if left <= 0:
		slots[index] = null
	else:
		slot.qty = left
	changed.emit()
	return moved


## Moves the stack in slot `index` onto slot `to_index` of `dest` (which may be this inventory),
## the way a drag and drop does: onto an empty slot it moves (as much as `dest`'s stack limit
## allows), onto the same item it tops that stack up, onto a different item the two swap places
## when each fits where the other was. Returns true if anything changed.
func transfer_to_slot(index: int, dest: Inventory, to_index: int) -> bool:
	if dest == null or index < 0 or index >= capacity or to_index < 0 or to_index >= dest.capacity:
		return false
	var src: Variant = slots[index]
	if src == null or (dest == self and index == to_index):
		return false
	var dst: Variant = dest.slots[to_index]
	if dst == null:
		var take: int = src.qty if src.has("tool") else mini(src.qty, dest.stack_limit(src.item))
		if take <= 0:
			return false
		if take >= src.qty:
			dest.slots[to_index] = src
			slots[index] = null
		else:
			dest.slots[to_index] = { "item": src.item, "qty": take }
			src.qty -= take
	elif dst.item == src.item and not dst.has("tool") and not src.has("tool"):
		var room := dest.stack_limit(dst.item) - int(dst.qty)
		if room <= 0:
			# A full stack: swapping identical stacks would change nothing.
			return false
		var moved := mini(room, int(src.qty))
		dst.qty += moved
		src.qty -= moved
		if src.qty <= 0:
			slots[index] = null
	else:
		if int(dst.qty) > stack_limit(dst.item) or int(src.qty) > dest.stack_limit(src.item):
			return false
		dest.slots[to_index] = src
		slots[index] = dst
	changed.emit()
	if dest != self:
		dest.changed.emit()
	return true


## Whether transfer_to_slot(index, dest, to_index) would change anything (for drop highlights).
func can_transfer_to_slot(index: int, dest: Inventory, to_index: int) -> bool:
	if dest == null or index < 0 or index >= capacity or to_index < 0 or to_index >= dest.capacity:
		return false
	var src: Variant = slots[index]
	if src == null or (dest == self and index == to_index):
		return false
	var dst: Variant = dest.slots[to_index]
	if dst == null:
		return src.has("tool") or dest.stack_limit(src.item) > 0
	if dst.item == src.item and not dst.has("tool") and not src.has("tool"):
		return int(dst.qty) < dest.stack_limit(dst.item)
	return int(dst.qty) <= stack_limit(dst.item) and int(src.qty) <= dest.stack_limit(src.item)


## Change in carried weight if transfer_to_slot(index, dest, to_index) ran now (for the load
## preview): only moves between a weighted and a weightless container change it.
func transfer_weight_delta(index: int, dest: Inventory, to_index: int) -> float:
	if not can_transfer_to_slot(index, dest, to_index) or weightless == dest.weightless:
		return 0.0
	var src: Dictionary = slots[index]
	var dst: Variant = dest.slots[to_index]
	var moved := 0
	var back := 0
	if dst == null:
		moved = src.qty if src.has("tool") else mini(src.qty, dest.stack_limit(src.item))
	elif dst.item == src.item and not dst.has("tool") and not src.has("tool"):
		moved = mini(dest.stack_limit(dst.item) - int(dst.qty), int(src.qty))
	else:
		moved = src.qty
		back = dst.qty
	var out_w: float = src.item.weight * moved
	var in_w: float = dst.item.weight * back if dst != null and back > 0 else 0.0
	# Leaving a weighted container lightens the load; arriving in one makes it heavier.
	return (in_w - out_w) if dest.weightless else (out_w - in_w)


# --- Stowed tools ---------------------------------------------------------------------------

## Puts a tool (with its durability and grade) into an empty slot; `at` picks the slot when it is
## free. Returns the slot used, or -1 when there is no room.
func stow_tool(tool: ToolInstance, at: int = -1) -> int:
	if tool == null:
		return -1
	var i := at if at >= 0 and at < capacity and slots[at] == null else slots.find(null)
	if i < 0:
		return -1
	slots[i] = { "item": tool.def, "qty": 1, "tool": tool }
	changed.emit()
	return i


## Takes the tool out of slot `index` (null if that slot holds no stowed tool).
func take_tool(index: int) -> ToolInstance:
	if index < 0 or index >= capacity or slots[index] == null or not slots[index].has("tool"):
		return null
	var tool: ToolInstance = slots[index].tool
	slots[index] = null
	changed.emit()
	return tool


## Every tool stowed here and in the Shimmer (so repairs reach them too).
func stowed_tools() -> Array[ToolInstance]:
	var out: Array[ToolInstance] = []
	for slot in slots:
		if slot != null and slot.has("tool"):
			out.append(slot.tool)
	if shimmer != null:
		out.append_array(shimmer.stowed_tools())
	return out


func has_stowed_tool(tool_id: StringName) -> bool:
	for t in stowed_tools():
		if t.def.id == tool_id:
			return true
	return false


# --- Weight ---------------------------------------------------------------------------------

## Weight carried in this container (0 in the Shimmer). The Shimmer's own contents are not
## included: they are weightless.
func weight() -> float:
	if weightless:
		return 0.0
	var total := 0.0
	for slot in slots:
		if slot != null:
			total += slot.item.weight * slot.qty
	return total


## Weight one slot's stack would add to the load if it sat in this container.
func stack_weight(index: int) -> float:
	if weightless or index < 0 or index >= capacity or slots[index] == null:
		return 0.0
	return slots[index].item.weight * slots[index].qty


## Units of `item` voluntary collection may still add before the pack reaches
## collect_weight_limit (a very large number when there is no limit or the item is weightless).
func weight_room_for(item: ItemDef) -> int:
	if collect_weight_limit == INF or item.weight <= 0.0:
		return 1 << 30
	return maxi(0, floori((collect_weight_limit - weight()) / item.weight + 0.0001))


## Picking things up (mining drops, ground items): like add(), but stops at
## collect_weight_limit. Returns how many units did NOT fit (by slots or by weight).
func collect(item: ItemDef, qty: int) -> int:
	var allowed := mini(qty, weight_room_for(item))
	return qty - allowed + add(item, allowed) if allowed > 0 else qty


## True when the weight limit (not a lack of slots) is what stops collection.
func too_heavy_to_collect(item: ItemDef) -> bool:
	return weight_room_for(item) <= 0


func used_slots() -> int:
	return capacity - free_slots()


## Quantity per item across the pack, in slot order: Array of { "item": ItemDef, "qty": int }.
func totals() -> Array:
	var order: Array = []
	var by_item := {}
	for slot in slots:
		if slot == null:
			continue
		if not by_item.has(slot.item):
			by_item[slot.item] = { "item": slot.item, "qty": 0 }
			order.append(by_item[slot.item])
		by_item[slot.item].qty += slot.qty
	return order


## Adds up to `qty` units; returns how many did NOT fit.
func add(item: ItemDef, qty: int) -> int:
	var remaining := qty
	for slot in slots:
		if remaining <= 0:
			break
		if slot != null and slot.item == item and not slot.has("tool") and slot.qty < stack_limit(item):
			var moved := mini(remaining, stack_limit(item) - slot.qty)
			slot.qty += moved
			remaining -= moved
	for i in capacity:
		if remaining <= 0:
			break
		if slots[i] == null:
			var moved := mini(remaining, stack_limit(item))
			slots[i] = { "item": item, "qty": moved }
			remaining -= moved
	if remaining != qty:
		changed.emit()
	return remaining


## Removes `qty` units if Rascal carries that many. Returns false (and removes nothing)
## otherwise. The pack is emptied first, then the Shimmer.
func remove(item: ItemDef, qty: int) -> bool:
	if count(item) < qty:
		return false
	var remaining := qty
	for i in range(capacity - 1, -1, -1):
		var slot = slots[i]
		if remaining > 0 and slot != null and slot.item == item:
			var taken := mini(remaining, slot.qty)
			slot.qty -= taken
			remaining -= taken
			if slot.qty <= 0:
				slots[i] = null
	if remaining > 0 and shimmer != null:
		shimmer.remove(item, remaining)
	changed.emit()
	return true


## Units of `item` Rascal carries: the pack plus the Shimmer, so anything put in the Shimmer can
## still be used (a support placed, ore stored) without moving it back first.
func count(item: ItemDef) -> int:
	return count_here(item) + (shimmer.count_here(item) if shimmer != null else 0)


## Units of `item` in this container alone.
func count_here(item: ItemDef) -> int:
	var total := 0
	for slot in slots:
		if slot != null and slot.item == item:
			total += slot.qty
	return total


func free_slots() -> int:
	return slots.count(null)
