class_name Inventory
extends RefCounted
## Minimal slot inventory: just enough to test mining. Each slot holds one item type up to its
## max_stack. The full inventory design (Shimmer slots, weight, bags) is deliberately deferred.

signal changed

var capacity: int
## Array of { "item": ItemDef, "qty": int } dictionaries, or null for an empty slot.
var slots: Array = []


func _init(p_capacity: int = 12) -> void:
	capacity = p_capacity
	slots.resize(capacity)


## Adds up to `qty` units; returns how many did NOT fit.
func add(item: ItemDef, qty: int) -> int:
	var remaining := qty
	for slot in slots:
		if remaining <= 0:
			break
		if slot != null and slot.item == item and slot.qty < item.max_stack:
			var moved := mini(remaining, item.max_stack - slot.qty)
			slot.qty += moved
			remaining -= moved
	for i in capacity:
		if remaining <= 0:
			break
		if slots[i] == null:
			var moved := mini(remaining, item.max_stack)
			slots[i] = { "item": item, "qty": moved }
			remaining -= moved
	if remaining != qty:
		changed.emit()
	return remaining


## Removes `qty` units if available. Returns false (and removes nothing) otherwise.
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
	changed.emit()
	return true


func count(item: ItemDef) -> int:
	var total := 0
	for slot in slots:
		if slot != null and slot.item == item:
			total += slot.qty
	return total


func free_slots() -> int:
	return slots.count(null)
