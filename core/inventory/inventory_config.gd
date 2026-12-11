class_name InventoryConfig
extends Resource
## Tunable inventory values (prototype, not balance). Edit res://data/config/inventory.tres.
## docs/TUNING.md explains every value in plain words.

## Slots in Rascal's pack. Each slot holds one kind of item up to that item's stack size.
@export_range(1, 60) var pack_slots: int = 12
## Weightless Shimmer slots. GAME_VISION.md settles the starting number at three.
@export_range(0, 12) var shimmer_slots: int = 3

@export_group("Shimmer stacks (INVENTORY_DESIGN.md prototype limits)")
## Raw materials (ore, coal) per Shimmer slot.
@export var shimmer_material_stack: int = 20
## Consumables (food, water, medicine) per Shimmer slot.
@export var shimmer_consumable_stack: int = 10
## Tools, equipment and large items (wooden supports count as large here) per Shimmer slot.
@export var shimmer_large_item_stack: int = 1
