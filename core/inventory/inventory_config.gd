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

@export_group("Carrying capacity (INVENTORY_DESIGN.md, author clarification)")
## Pounds of hauling capacity per point of STR and END each. Capacity =
## str_end_lb * (STR + END) + dex_int_lb * (DEX + INT), before bag bonuses.
@export var str_end_lb: float = 20.0
## Pounds per point of DEX and INT each.
@export var dex_int_lb: float = 10.0
## Flat pounds added on top (a future bag bonus; 0 for now).
@export var bonus_lb: float = 0.0

@export_group("Encumbrance tiers (share of capacity; prototype values, exact penalties pending)")
## Up to this share Rascal is comfortable: no penalty.
@export var comfortable_share: float = 0.75
## Up to this share he is burdened: sprinting costs more.
@export var burdened_share: float = 1.0
## Up to this share he is overloaded: slower and no sprint.
@export var overloaded_share: float = 1.25
## Up to this share he is straining: very slow. Above it he can't pick anything else up.
@export var straining_share: float = 1.5
## Sprint reserve cost multiplier while burdened.
@export var burdened_sprint_cost: float = 1.5
## Walking speed multiplier while overloaded.
@export var overloaded_speed: float = 0.8
## Walking speed multiplier while straining or worse.
@export var straining_speed: float = 0.55
