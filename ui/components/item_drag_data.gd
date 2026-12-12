class_name ItemDragData
extends RefCounted
## What is being dragged when the player drags an item slot (UiItemSlot). Godot's own drag and
## drop carries it, so any Control can accept an item by overriding _can_drop_data() /
## _drop_data() and checking `data is ItemDragData`: the pack window does, and the hotbar can
## do the same to make item buttons (is_usable() says which items qualify).
##
## The data only describes the source; the drop target decides what to do and asks the source's
## container to do it (Inventory.transfer_to_slot, InventoryFeature.equip_from_slot, ...).

## Where it came from: &"pack", &"shimmer", &"belt" (a carried tool), &"hand" (the held tool).
var source: StringName
## The container for pack and Shimmer drags (null for tools on the belt).
var inventory: Inventory
## Slot index in `inventory`, or the tool's index on the belt.
var index := -1
var belt: ToolBelt
var item: ItemDef
var qty := 0
var grade: StringName = &""
## The tool itself for belt drags and stowed tools.
var tool: ToolInstance


static func from_slot(p_source: StringName, inv: Inventory, i: int) -> ItemDragData:
	if inv == null or i < 0 or i >= inv.capacity or inv.slots[i] == null:
		return null
	var d := ItemDragData.new()
	d.source = p_source
	d.inventory = inv
	d.index = i
	var slot: Dictionary = inv.slots[i]
	d.item = slot.item
	d.qty = slot.qty
	d.tool = slot.get("tool")
	return d


static func from_belt(p_belt: ToolBelt, i: int, p_source: StringName = &"belt") -> ItemDragData:
	if p_belt == null or i < 0 or i >= p_belt.tools.size():
		return null
	var d := ItemDragData.new()
	d.source = p_source
	d.belt = p_belt
	d.index = i
	d.tool = p_belt.tools[i]
	d.item = d.tool.def
	d.qty = 1
	return d


func is_tool() -> bool:
	return tool != null or item is ToolDef


func from_belt_source() -> bool:
	return source == &"belt" or source == &"hand"


## Usable from a hotbar: consumables (potions, food, rope) and placeables.
func is_usable() -> bool:
	return item != null and item.category in [ItemDef.Category.CONSUMABLE, ItemDef.Category.PLACEABLE]


## Still describes what is really there (nothing moved it while the drag was under way).
func is_current() -> bool:
	if from_belt_source():
		return belt != null and index < belt.tools.size() and belt.tools[index] == tool
	return inventory != null and index < inventory.capacity and inventory.slots[index] != null \
			and inventory.slots[index].item == item
