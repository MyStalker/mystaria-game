class_name Inventory
extends RefCounted
## Minimal slot inventory: just enough to test mining. Each slot holds one item type up to its
## max_stack. The full inventory design (weight, bags, Shimmer rules) is deliberately deferred.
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


func _init(p_capacity: int = 12) -> void:
	capacity = p_capacity
	slots.resize(capacity)


## Rascal's starting pack with its Shimmer slots, sized by data/config/inventory.tres.
static func starting_pack() -> Inventory:
	var config: InventoryConfig = load(CONFIG_PATH)
	var pack := Inventory.new(config.pack_slots)
	pack.shimmer = Inventory.new(config.shimmer_slots)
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
		if slot != null and slot.item == item and slot.qty < stack_limit(item):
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
